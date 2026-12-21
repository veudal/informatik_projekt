import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:informatik_projekt/models/invitation_response.dart';
import 'package:informatik_projekt/models/invitation_status.dart';
import 'package:informatik_projekt/models/shopping_list_preview.dart';
import 'package:informatik_projekt/models/shopping_list.dart';
import 'package:uuid/uuid.dart';

import '../config/app_config.dart';
import '../models/app_notification.dart';
import '../models/calendar_entry.dart';
import '../models/family.dart';
import '../models/goal.dart';
import '../models/goal_contribution.dart';
import '../models/task.dart';
import '../models/transaction.dart';
import '../models/wallet.dart';
import 'session_cache.dart';

part 'task_api.dart';

class ApiService {
  final storage = const FlutterSecureStorage();
  static const String baseUrl = AppConfig.apiBaseUrl;

  static const _jsonHeader = {'Content-Type': 'application/json'};
  static const _okOrCreated = {200, 201};

  // In-flight member-list requests, so parallel callers (Home, Savings and
  // the Calendar) share one request instead of three.
  static final Map<String, Future<List<Map<String, dynamic>>>>
  _pendingFamilyMembers = {};

  Future<Map<String, String>> _authorizationHeaders({
    bool includeJsonContentType = false,
  }) async {
    final token = await storage.read(key: AppConfig.storageTokenKey);
    if (token == null || token.isEmpty) throw Exception('Nicht angemeldet');

    return {
      'Authorization': 'Bearer $token',
      if (includeJsonContentType) ..._jsonHeader,
    };
  }

  // Auth request; logs out on 401. ok: null = caller checks status.
  Future<http.Response> _call(
    String method,
    String path, {
    Object? body,
    Set<int>? ok = const {200},
    String error = 'HTTP Error',
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final hasBody = method == 'POST' || method == 'PUT';
    final headers = await _authorizationHeaders(
      includeJsonContentType: hasBody,
    );
    final json = body == null ? null : jsonEncode(body);
    final response = await switch (method) {
      'POST' => http.post(uri, headers: headers, body: json),
      'PUT' => http.put(uri, headers: headers, body: json),
      'DELETE' => http.delete(uri, headers: headers),
      _ => http.get(uri, headers: headers),
    };

    if (response.statusCode == 401) {
      await logout();
      throw SessionExpiredException();
    }
    if (ok != null && !ok.contains(response.statusCode)) {
      throw Exception('$error (Status: ${response.statusCode})');
    }
    return response;
  }

  List<Map<String, dynamic>> _jsonList(
    http.Response response,
    String what, {
    bool lenient = false,
  }) {
    final decoded = jsonDecode(response.body);
    final error = FormatException('Unexpected $what data from server');
    if (decoded is! List) throw error;
    if (lenient) return decoded.whereType<Map<String, dynamic>>().toList();
    return decoded
        .map((e) => e is Map<String, dynamic> ? e : throw error)
        .toList();
  }

  Map<String, dynamic> _jsonMap(http.Response response) =>
      jsonDecode(response.body) as Map<String, dynamic>;

  Future<void> renewToken() async {
    try {
      final response = await _call('POST', '/auth/renew');
      await storage.write(
        key: AppConfig.storageTokenKey,
        value: _jsonMap(response)['token'] as String,
      );
    } on SessionExpiredException {
      rethrow; // token rejected
    } catch (_) {
      // offline or server unavailable: keep the current token
    }
  }

  Future<bool> restoreSession() async {
    if (!await isAuthenticated()) return false;
    try {
      await renewToken();
      return true;
    } on SessionExpiredException {
      return false;
    }
  }

  Future<bool> isAuthenticated() async {
    final token = await storage.read(key: AppConfig.storageTokenKey);
    return token != null && token.isNotEmpty;
  }

  Future<void> logout() async {
    SessionCache.clear();
    await storage.delete(key: AppConfig.storageTokenKey);
  }

  Future<bool> login(String email, String password) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/login'),
      headers: _jsonHeader,
      body: jsonEncode({'email': email, 'password': password}),
    );
    if (response.statusCode != 200) return false;

    final body = jsonDecode(response.body);
    if (body is! Map<String, dynamic> ||
        body['token'] is! String ||
        (body['token'] as String).isEmpty) {
      throw const FormatException('Login response does not contain a token');
    }

    await storage.write(
      key: AppConfig.storageTokenKey,
      value: body['token'] as String,
    );
    return true;
  }

  Future<bool> isEmailRegistered(String email) async {
    final response = await http.get(
      Uri.parse(
        '$baseUrl/auth/check-email?email=${Uri.encodeQueryComponent(email)}',
      ),
      headers: _jsonHeader,
    );
    return response.statusCode == 200;
  }

  Future<Map<String, dynamic>> register(
    String email,
    String password,
    String firstName,
    String lastName,
    String displayName,
    DateTime birthDate,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/register'),
      headers: _jsonHeader,
      body: jsonEncode({
        'email': email,
        'password': password,
        'firstName': firstName,
        'lastName': lastName,
        'displayName': displayName,
        'birthDate': birthDate.toIso8601String(),
        'role': 'admin',
      }),
    );

    return {
      'success': _okOrCreated.contains(response.statusCode),
      'statusCode': response.statusCode,
      'body': response.body,
    };
  }

  Future<http.Response> authGet(String path) async => http.get(
    Uri.parse('$baseUrl$path'),
    headers: await _authorizationHeaders(),
  );

  Future<Map<String, dynamic>> getMe() async => _jsonMap(
    await _call('GET', '/users/me', error: 'Fehler beim Laden des Profils'),
  );

  Future<Family?> getFamily() async {
    // Fetched once by the splash screen; later callers reuse the cached one.
    final cached = SessionCache.family;
    if (cached != null) return cached;

    final response = await _call(
      'GET',
      '/family',
      ok: {200, 204, 404},
      error: 'Failed to load family',
    );
    if (response.statusCode != 200) return null;

    final body = response.body.trim();
    if (body.isEmpty || body == 'null') return null;

    final decoded = jsonDecode(body);
    if (decoded == null) return null;

    final Family family;
    if (decoded is List) {
      if (decoded.isEmpty) return null;
      family = Family.fromJson(decoded.first);
    } else if (decoded is Map<String, dynamic>) {
      family = Family.fromJson(decoded);
    } else {
      throw const FormatException('Unexpected family data from server');
    }

    SessionCache.setFamily(family);
    return family;
  }

  Future<Family> createFamily(String name, String description) async {
    final response = await _call(
      'POST',
      '/families',
      body: {'name': name, 'description': description},
      ok: null,
    );
    if (_okOrCreated.contains(response.statusCode)) {
      final family = Family.fromJson(jsonDecode(response.body));
      SessionCache.setFamily(family);
      return family;
    }

    var message = 'Failed to create family';
    if (response.body.isNotEmpty) {
      final data = jsonDecode(response.body);
      if (data is Map<String, dynamic> && data['message'] is String) {
        message = data['message'] as String;
      }
    }
    throw Exception('$message (Status: ${response.statusCode})');
  }

  Future<void> joinFamily(String familyId) async {
    final http.Response response;
    try {
      response = await _call('POST', '/families/$familyId/join', ok: null);
    } on SessionExpiredException {
      rethrow;
    } catch (error) {
      throw FamilyJoinException(
        'Network error while joining the family: $error',
      );
    }

    switch (response.statusCode) {
      case 200 || 201 || 204:
        SessionCache.clear(); // membership changed, cached data is stale
        return;
      case 404:
        throw FamilyJoinException(
          'No family was found for this code. '
          'Please double-check the QR code.',
        );
      case 409:
        throw FamilyJoinException('You are already a member of this family.');
      default:
        throw FamilyJoinException(
          'Diese Familie konnte nicht beigetreten werden '
          '(Status: ${response.statusCode}).',
        );
    }
  }

  /// Removes the user from their current family (`/families/leave`).
  ///
  /// Throws [ApiException] with a user-friendly message on failure. On
  /// success the session cache is cleared, because every cached family
  /// datum becomes stale once the membership ends.
  Future<void> leaveFamily() async {
    final http.Response response;
    try {
      response = await _call('POST', '/families/leave', ok: null);
    } on SessionExpiredException {
      rethrow;
    } catch (error) {
      throw ApiException(
        'Netzwerkfehler beim Verlassen der Familie: $error',
        0,
      );
    }

    switch (response.statusCode) {
      case 200 || 204:
        // The membership ended, cached data is stale.
        SessionCache.clear();
        return;
      case 400:
        throw ApiException('Du gehörst keiner Familie an.', 400);
      case 409:
        throw ApiException(
          'Du bist der letzte Admin der Familie. Übertrage deine '
          'Admin-Rechte auf ein anderes Mitglied, bevor du gehst.',
          409,
        );
      default:
        throw ApiException(
          'Familie konnte nicht verlassen werden '
          '(Status: ${response.statusCode}).',
          response.statusCode,
        );
    }
  }

  /// The calendar and the member names are derived from the same endpoint.
  /// It is fetched once and cached; parallel callers share one request.
  Future<List<Map<String, dynamic>>> _familyMembers(String familyId) {
    final cached = SessionCache.familyMembers(familyId);
    if (cached != null) return Future.value(cached);

    return _pendingFamilyMembers.putIfAbsent(familyId, () {
      return _fetchFamilyMembers(familyId).whenComplete(() {
        _pendingFamilyMembers.remove(familyId);
      });
    });
  }

  Future<List<Map<String, dynamic>>> _fetchFamilyMembers(
    String familyId,
  ) async {
    final response = await _call(
      'GET',
      '/users/family/$familyId',
      error: 'Fehler beim Laden der Familienmitglieder',
    );
    final decoded = jsonDecode(response.body);
    final members = decoded is List
        ? decoded.whereType<Map<String, dynamic>>().toList()
        : <Map<String, dynamic>>[];
    SessionCache.setFamilyMembers(familyId, members);
    return members;
  }

  Future<List<CalendarEntry>> getCalendarEntries(String familyId) async {
    final members = await _familyMembers(familyId);
    return members
        .where((member) => member['birthDate'] != null)
        .map(CalendarEntry.fromMember)
        .toList();
  }

  /// Deadlines of all goals of the family that have one.
  Future<List<CalendarEntry>> getGoalDeadlineEntries(String familyId) async {
    final goals = await getGoalsForFamily(familyId);
    return goals
        .where((goal) => goal.deadline != null)
        .map(CalendarEntry.fromGoal)
        .toList();
  }

  Future<Map<String, String>> getFamilyMemberNames(String familyId) async {
    final members = await _familyMembers(familyId);
    final names = <String, String>{};
    for (final user in members) {
      final id = user['id']?.toString();
      if (id == null) continue;
      final firstName = user['firstName']?.toString().trim() ?? '';
      final displayName = user['displayName']?.toString().trim() ?? '';
      names[id] = firstName.isNotEmpty ? firstName : displayName;
    }
    return names;
  }

  Future<List<WalletAccount>> getWalletsForFamily(String familyId) async {
    final response = await _call(
      'GET',
      '/wallets/family/$familyId',
      error: 'Failed to load wallets',
    );
    return _jsonList(response, 'wallet').map(WalletAccount.fromJson).toList();
  }

  Future<List<WalletAccount>> getFamilyWalletsForFamily(String familyId) async {
    final response = await _call(
      'GET',
      '/family-wallets/family/$familyId',
      error: 'Failed to load family wallets',
    );
    return _jsonList(
      response,
      'family wallet',
    ).map(WalletAccount.fromFamilyWalletJson).toList();
  }

  Future<void> createFamilyWallet(String familyId, String name) => _call(
    'POST',
    '/family-wallets',
    body: {
      'familyId': familyId,
      'kind': 'family',
      'name': name,
      'currency': 'EUR',
      'balanceCents': 0,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    },
    ok: _okOrCreated,
    error: 'Failed to create family wallet',
  );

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
    final response = await _call(
      'GET',
      '/wallets/balance/$walletId',
      error: 'Fehler beim Laden des Kontostands',
    );
    return int.parse(response.body.trim());
  }

  Future<List<Transaction>> getTransactionsByWallet(String walletId) async {
    final response = await _call(
      'GET',
      '/transactions/wallet/$walletId',
      error: 'Fehler beim Laden der Transaktionen',
    );
    return _jsonList(
      response,
      'transaction',
    ).map(Transaction.fromJson).toList();
  }

  Future<List<Transaction>> getTransactionsByFamilyWallet(
    String familyWalletId,
  ) async {
    final response = await _call(
      'GET',
      '/transactions/family-wallet/$familyWalletId',
      error: 'Fehler beim Laden der Familienkonto-Transaktionen',
    );
    return _jsonList(
      response,
      'transaction',
    ).map(Transaction.fromJson).toList();
  }

  Future<void> createTransaction(
    String walletId,
    String familyWalletId,
    int amountCents,
    String kind,
    String note,
  ) => _call(
    'POST',
    '/transactions',
    body: {
      'walletId': walletId,
      'familyWalletId': familyWalletId,
      'amountCents': amountCents,
      'kind': kind,
      'note': note,
    },
    ok: _okOrCreated,
    error: 'Fehler beim Erstellen der Transaktion',
  );

  Future<void> createMemberTransfer(
    String fromWalletId,
    String toWalletId,
    int amountCents,
    String note,
  ) => _call(
    'POST',
    '/transactions/member-transfer',
    body: {
      'fromWalletId': fromWalletId,
      'toWalletId': toWalletId,
      'amountCents': amountCents,
      'note': note,
    },
    ok: _okOrCreated,
    error: 'Fehler bei der Überweisung',
  );

  Future<void> createExternalTransfer(
    String familyWalletId, {
    required bool isDeposit,
    required int amountCents,
    required String bankName,
    String? note,
  }) async {
    final response = await _call(
      'POST',
      '/family-wallets/$familyWalletId/external-transfer',
      body: {
        'direction': isDeposit ? 'deposit' : 'withdrawal',
        'amountCents': amountCents,
        'bankName': bankName,
        'note': note,
      },
      ok: null,
    );
    if (response.statusCode == 400 && !isDeposit) {
      throw Exception('Nicht genügend Guthaben auf dem Familienkonto');
    }
    if (!_okOrCreated.contains(response.statusCode)) {
      throw Exception(
        'Fehler bei der ${isDeposit ? 'Einzahlung' : 'Auszahlung'} '
        '(Status: ${response.statusCode})',
      );
    }
  }

  // amountCents: + deposit, - withdrawal (family wallet view)
  Future<List<Transaction>> getExternalTransfers(String familyWalletId) async {
    final response = await _call(
      'GET',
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

  /// Bucht das gesammelte Geld eines erreichten Ziels auf das Familienkonto.
  Future<void> collectGoal(String goalId) async {
    final response = await _call('POST', '/goals/$goalId/collect', ok: null);
    if (!_okOrCreated.contains(response.statusCode)) {
      throw ApiException(_errorMessage(response), response.statusCode);
    }
  }

  Future<List<Goal>> getGoalsForFamily(String familyId) async {
    final response = await _call(
      'GET',
      '/goals/family/$familyId',
      error: 'Fehler beim Laden der Ziele',
    );
    return _jsonList(
      response,
      'goal',
      lenient: true,
    ).map(Goal.fromJson).toList();
  }

  Future<Goal> createGoal({
    required String familyId,
    required String name,
    required int targetCents,
    DateTime? deadline,
    List<String> participantIds = const [],
  }) async {
    final response = await _call(
      'POST',
      '/goals',
      body: {
        'familyId': familyId,
        'goalName': name,
        'targetCents': targetCents,
        if (deadline != null)
          'deadline': deadline.toIso8601String().substring(0, 10),
        'participantIds': participantIds,
      },
      ok: _okOrCreated,
      error: 'Fehler beim Erstellen des Ziels',
    );
    return Goal.fromJson(_jsonMap(response));
  }

  Future<List<GoalContribution>> getContributionsForGoal(String goalId) async {
    final response = await _call(
      'GET',
      '/goal-contributions/goal/$goalId',
      error: 'Fehler beim Laden der Einzahlungen',
    );
    return _jsonList(
      response,
      'contribution',
      lenient: true,
    ).map(GoalContribution.fromJson).toList();
  }

  Future<GoalContribution> createGoalContribution({
    required String goalId,
    required int amountCents,
  }) async {
    final response = await _call(
      'POST',
      '/goal-contributions',
      body: {'goalId': goalId, 'amountCents': amountCents},
      ok: null,
    );
    if (_okOrCreated.contains(response.statusCode)) {
      return GoalContribution.fromJson(_jsonMap(response));
    }
    throw ApiException(_errorMessage(response), response.statusCode);
  }

  /// Alle Benachrichtigungen des angemeldeten Benutzers, neueste zuerst.
  Future<List<AppNotification>> getNotifications() async {
    final response = await _call(
      'GET',
      '/notifications',
      error: 'Fehler beim Laden der Benachrichtigungen',
    );
    return _jsonList(
      response,
      'notification',
      lenient: true,
    ).map(AppNotification.fromJson).toList();
  }

  /// Markiert eine Benachrichtigung als gelesen (beim Öffnen).
  Future<void> markNotificationRead(String id) => _call(
    'POST',
    '/notifications/$id/read',
    error: 'Fehler beim Markieren der Benachrichtigung',
  );

  String? _serverMessage(http.Response response) {
    try {
      final data = jsonDecode(response.body);
      if (data is Map<String, dynamic>) {
        final msg = (data['message'] ?? '').toString().trim();
        if (msg.isNotEmpty) return msg;
      }
    } catch (_) {}
    return null;
  }

  String _errorMessage(http.Response response) {
    final message = _serverMessage(response);
    if (message != null) return message;

    return switch (response.statusCode) {
      400 => 'Ungültiger Betrag oder nicht genügend Guthaben.',
      403 => 'Du darfst in dieses Ziel nicht einzahlen.',
      404 => 'Ziel oder Konto wurde nicht gefunden.',
      >= 500 => 'Serverfehler. Bitte versuche es später erneut.',
      _ => 'Einzahlung fehlgeschlagen (Status: ${response.statusCode}).',
    };
  }

  Future<String> createInvitation() async {
    final response = await _call(
      'POST',
      '/family/invite/create-invitation',
      ok: {201},
    );
    return _jsonMap(response)['id'] as String;
  }

  Future<String?> pollJoinRequest(String id) {
    return storage
        .read(key: AppConfig.storageTokenKey)
        .then((token) {
          return http.get(
            Uri.parse('$baseUrl/family/invite/poll-redeemer/$id'),
            headers: {'Authorization': 'Bearer $token'},
          );
        })
        .then((response) {
          if (response.statusCode == HttpStatus.noContent) {
            return null;
          } else if (response.statusCode == HttpStatus.ok) {
            return jsonDecode(response.body)['display_name'] as String;
          } else {
            throw Exception('HTTP Error ${response.statusCode}');
          }
        });
  }

  Future<void> respondRedeemer(String id, InvitationResponse response) {
    return storage
        .read(key: AppConfig.storageTokenKey)
        .then((token) {
          return http.post(
            Uri.parse('$baseUrl/family/invite/respond-redeemer/$id'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'response': response.name.toUpperCase()}),
          );
        })
        .then((response) {
          if (response.statusCode != HttpStatus.ok) {
            throw Exception('HTTP Error ${response.statusCode}');
          }
        });
  }

  Future<void> redeem(String id) async {
    await _call('POST', '/family/invite/redeem/$id');
    // The user joined a family, cached data is stale.
    SessionCache.clear();
  }

  Future<InvitationStatus> pollStatus(String id) {
    return storage
        .read(key: AppConfig.storageTokenKey)
        .then((token) {
          return http.get(
            Uri.parse('$baseUrl/family/invite/poll-status/$id'),
            headers: {'Authorization': 'Bearer $token'},
          );
        })
        .then((response) {
          if (response.statusCode == HttpStatus.ok) {
            String status = jsonDecode(response.body)['status'] as String;

            return InvitationStatus.fromString(status) ??
                InvitationStatus.invalidated;
          } else if (response.statusCode == HttpStatus.badRequest) {
            throw Exception(
              'The Request may be expired or already used by another user.',
            );
          } else {
            throw Exception('HTTP Error ${response.statusCode}');
          }
        });
  }

  Future<List<ShoppingListPreview>> getShoppingListPreviews() {
    return storage
        .read(key: AppConfig.storageTokenKey)
        .then((token) {
          return http.get(
            Uri.parse('$baseUrl/family/shopping-list/get-previews'),
            headers: {'Authorization': 'Bearer $token'},
          );
        })
        .then((response) {
          if (response.statusCode == HttpStatus.ok) {
            dynamic json = jsonDecode(response.body);

            List<dynamic> previews = json['previews'] as List<dynamic>;

            List<ShoppingListPreview> p = previews.map((element) {
              return ShoppingListPreview.fromJson(element);
            }).toList();

            return p;
          } else {
            throw Exception('HTTP Error ${response.statusCode}');
          }
        });
  }

  Future<ShoppingList> getShoppingList(
    UuidValue shoppingListId,
  ) {
    return storage
        .read(key: AppConfig.storageTokenKey)
        .then((token) {
          return http.get(
            Uri.parse(
              '$baseUrl/family/shopping-list/get/${shoppingListId.toString()}',
            ),
            headers: {'Authorization': 'Bearer $token'},
          );
        })
        .then((response) {
          if (response.statusCode == HttpStatus.ok) {
            return ShoppingList.fromJson(jsonDecode(response.body));
          } else {
            throw Exception('HTTP Error ${response.statusCode}');
          }
        });
  }

  Future<bool> addShoppingList(String name) {
    return storage
        .read(key: AppConfig.storageTokenKey)
        .then((token) {
          return http.post(
            Uri.parse('$baseUrl/family/shopping-list/add'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'name': name}),
          );
        })
        .then((response) {
          return response.statusCode == HttpStatus.ok;
        });
  }

  Future<bool> changeShoppingListName(UuidValue id, String name) {
    return storage
        .read(key: AppConfig.storageTokenKey)
        .then((token) {
          return http.post(
            Uri.parse('$baseUrl/family/shopping-list/change-name'),
            headers: {// Your deletion logic goes here.
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'id': id.toString(), 'name': name}),
          );
        })
        .then((response) {
          return response.statusCode == HttpStatus.ok;
        });
  }

  Future<void> deleteShoppingList(UuidValue id) {
    return storage
        .read(key: AppConfig.storageTokenKey)
        .then((token) {
          return http.post(
            Uri.parse('$baseUrl/family/shopping-list/delete'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'id': id.toString()}),
          );
        }).then((_) {});
  }

  Future<bool> addShoppingListEntry(UuidValue shoppingListId, String name, int priceCents, int amount) {
    return storage
        .read(key: AppConfig.storageTokenKey)
        .then((token) {
          return http.post(
            Uri.parse('$baseUrl/family/shopping-list/entry/add'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'shoppingListId': shoppingListId.toString(),
              'name': name,
              'priceCents': priceCents,
              'amount': amount
            }),
          );
        }).then((response) {
          if (response.statusCode != HttpStatus.ok) {
            throw Exception('HTTP Error: ${response.statusCode}');
          }

          return true;
        });
  }

  Future<bool> editShoppingListEntry(UuidValue id, String name, int priceCents, int amount) {
    return storage
        .read(key: AppConfig.storageTokenKey)
        .then((token) {
          return http.post(
            Uri.parse('$baseUrl/family/shopping-list/entry/edit'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'id': id.toString(),
              'name': name,
              'priceCents': priceCents,
              'amount': amount
            }),
          );
        }).then((response) {
          if (response.statusCode != HttpStatus.ok) {
            throw Exception('HTTP Error: ${response.statusCode}');
          }

          return true;
        });
  }

  Future<void> deleteShoppingListEntry(UuidValue id) {
    return storage
        .read(key: AppConfig.storageTokenKey)
        .then((token) {
          return http.post(
            Uri.parse('$baseUrl/family/shopping-list/entry/delete'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'id': id.toString()
            }),
          );
        }).then((_) {});
  }
}

class FamilyJoinException implements Exception {
  FamilyJoinException(this.message);

  final String message;

  @override
  String toString() => message;
}

class SessionExpiredException implements Exception {
  @override
  String toString() => 'Session expired';
}

class ApiException implements Exception {
  ApiException(this.message, this.statusCode);

  final String message;
  final int statusCode;

  @override
  String toString() => message;
}
