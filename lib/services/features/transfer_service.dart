import 'dart:convert';
import 'dart:io';

import 'package:informatik_projekt/services/api_service_base.dart';

import '../../models/transaction.dart';
import '../../models/wallet.dart';

mixin TransferService on ApiServiceBase {
  Future<List<WalletAccount>> getWalletsForFamily(String familyId) async {
    final response = await get(
      '/wallets/family/$familyId',
      error: 'Failed to load wallets',
    );
    return jsonList(response, 'wallet').map(WalletAccount.fromJson).toList();
  }

  Future<List<WalletAccount>> getFamilyWalletsForFamily(String familyId) async {
    final response = await get(
      '/family-wallets/family/$familyId',
      error: 'Failed to load family wallets',
    );
    return jsonList(
      response,
      'family wallet',
    ).map(WalletAccount.fromFamilyWalletJson).toList();
  }

  Future<void> createFamilyWallet(String familyId, String name) {
    return post(
      '/family-wallets',
      body: {
        'familyId': familyId,
        'kind': 'family',
        'name': name,
        'currency': 'EUR',
        'balanceCents': 0,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      },
      ok: ApiServiceBase.okOrCreated,
      error: 'Failed to create family wallet',
    );
  }

  /// Lädt alle Buchungen eines Kontos und berechnet daraus den Kontostand.
  /// Beträge sind aus Sicht des Kontos vorzeichenbehaftet (+ Zufluss, - Abfluss),
  /// sortiert nach Datum. Home und Kontodetails nutzen beide diese Methode,
  /// damit sie immer denselben Kontostand anzeigen.
  Future<({int balanceCents, List<Transaction> transactions})> loadWalletLedger(
    String walletId, {
    required bool isFamilyWallet,
  }) async {
    final List<Transaction> transactions;
    if (isFamilyWallet) {
      final results = await Future.wait([
        getTransactionsByFamilyWallet(walletId),
        getExternalTransfers(walletId),
      ]);
      // Überweisung an ein Mitglied ist dort als Gutschrift (+) gespeichert
      // -> für das Familienkonto ein Abfluss (-)
      final memberTransfers = results[0].map(
        (tx) => Transaction(
          id: tx.id,
          amountCents: -tx.amountCents,
          kind: tx.kind,
          note: tx.note,
          createdAt: tx.createdAt,
        ),
      );
      transactions = [...memberTransfers, ...results[1]];
    } else {
      transactions = await getTransactionsByWallet(walletId);
    }
    transactions.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final balance = transactions.fold<int>(
      0,
      (sum, tx) => sum + tx.amountCents,
    );
    return (balanceCents: balance, transactions: transactions);
  }

  Future<int> getWalletBalance(String walletId) async {
    final response = await get(
      '/wallets/balance/$walletId',
      error: 'Fehler beim Laden des Kontostands',
    );
    return int.parse(response.body.trim());
  }

  Future<List<Transaction>> getTransactionsByWallet(String walletId) async {
    final response = await get(
      '/transactions/wallet/$walletId',
      error: 'Fehler beim Laden der Transaktionen',
    );
    return jsonList(response, 'transaction').map(Transaction.fromJson).toList();
  }

  Future<List<Transaction>> getTransactionsByFamilyWallet(
    String familyWalletId,
  ) async {
    final response = await get(
      '/transactions/family-wallet/$familyWalletId',
      error: 'Fehler beim Laden der Familienkonto-Transaktionen',
    );
    return jsonList(response, 'transaction').map(Transaction.fromJson).toList();
  }

  Future<void> createTransaction(
    String walletId,
    String familyWalletId,
    int amountCents,
    String kind,
    String note,
  ) {
    return post(
      '/transactions',
      body: {
        'walletId': walletId,
        'familyWalletId': familyWalletId,
        'amountCents': amountCents,
        'kind': kind,
        'note': note,
      },
      ok: ApiServiceBase.okOrCreated,
      error: 'Fehler beim Erstellen der Transaktion',
    );
  }

  Future<void> createMemberTransfer(
    String fromWalletId,
    String toWalletId,
    int amountCents,
    String note,
  ) {
    return post(
      '/transactions/member-transfer',
      body: {
        'fromWalletId': fromWalletId,
        'toWalletId': toWalletId,
        'amountCents': amountCents,
        'note': note,
      },
      ok: ApiServiceBase.okOrCreated,
      error: 'Fehler bei der Überweisung',
    );
  }

  Future<void> createExternalTransfer(
    String familyWalletId, {
    required bool isDeposit,
    required int amountCents,
    required String bankName,
    String? note,
  }) async {
    final response = await post(
      '/family-wallets/$familyWalletId/external-transfer',
      body: {
        'direction': isDeposit ? 'deposit' : 'withdrawal',
        'amountCents': amountCents,
        'bankName': bankName,
        'note': note,
      },
      ok: null,
    );
    if (response.statusCode == HttpStatus.badRequest && !isDeposit) {
      throw Exception('Nicht genügend Guthaben auf dem Familienkonto');
    }
    if (!ApiServiceBase.okOrCreated.contains(response.statusCode)) {
      throw Exception(
        'Fehler bei der ${isDeposit ? 'Einzahlung' : 'Auszahlung'} '
        '(Status: ${response.statusCode})',
      );
    }
  }

  // amountCents: + deposit, - withdrawal (family wallet view)
  Future<List<Transaction>> getExternalTransfers(String familyWalletId) async {
    final response = await get(
      '/external-transfers/family-wallet/$familyWalletId',
      error: 'Fehler beim Laden der Bankbuchungen',
    );
    return (jsonDecode(response.body) as List).map((raw) {
      final json = raw as Map<String, dynamic>;
      final amount = (json['amountCents'] ?? json['amount_cents'] ?? 0) as num;
      final bank = json['bankName']?.toString() ?? 'Externe Bank';
      final note = json['note']?.toString() ?? '';
      final isDeposit = amount >= 0;
      final createdAt = DateTime.parse(
        json['createdAt'] ?? DateTime.now().toIso8601String(),
      );
      // Abgeholtes Sparziel (vom Backend mit Absender "Sparziel" gebucht)
      if (isDeposit && bank == 'Sparziel') {
        // Notiz hat das Format "<Ziel-ID>|<Zielname>" – nur den Namen anzeigen
        final sep = note.indexOf('|');
        final goalName = sep >= 0 ? note.substring(sep + 1) : note;
        return Transaction(
          id: json['id']?.toString() ?? '',
          amountCents: amount.toInt(),
          kind: 'goal_payout',
          note: goalName.isEmpty
              ? 'Sparziel abgeholt'
              : 'Sparziel „$goalName“ abgeholt',
          createdAt: createdAt,
        );
      }
      return Transaction(
        id: json['id']?.toString() ?? '',
        amountCents: amount.toInt(),
        kind: isDeposit ? 'external_deposit' : 'external_withdrawal',
        note:
            '${isDeposit ? 'Von' : 'An'} $bank${note.isEmpty ? '' : ' · $note'}',
        createdAt: DateTime.parse(
          json['createdAt'] ?? DateTime.now().toIso8601String(),
        ),
      );
    }).toList();
  }
}
