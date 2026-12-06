import 'package:flutter/material.dart';

import '../../models/family.dart';
import '../../models/wallet.dart';
import '../../services/api_service.dart';
import '../calendar/calendar.dart';
import '../wallet_details_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ApiService _apiService = ApiService();
  late Future<_HomeData> _homeData;
  bool _isCreatingFamilyWallet = false;

  @override
  void initState() {
    super.initState();
    _homeData = _loadHomeData();
  }

  Future<_HomeData> _loadHomeData() async {
    final family = await _apiService.getFamily();
    if (family == null) return const _HomeData(family: null, accounts: []);

    String? userName;
    try {
      final me = await _apiService.getMe();
      userName = me['displayName']?.toString().trim();
    } catch (_) {
      // Greeting works without a name
    }

    final wallets = await Future.wait([
      _apiService.getWalletsForFamily(family.id),
      _apiService.getFamilyWalletsForFamily(family.id),
    ]);

    Map<String, String> memberNames = const {};
    try {
      memberNames = await _apiService.getFamilyMemberNames(family.id);
    } catch (_) {
      // Namen sind nur für die Anzeige – bei Fehler "Einzelkonto" ohne Namen anzeigen
    }

    final memberAccounts = await Future.wait(
      wallets.first.map((wallet) async {
        final balance = await _apiService.getWalletBalance(wallet.id);
        return _AccountData(wallet: wallet, balanceCents: balance);
      }),
    );
    final familyAccounts = wallets.last
        .map(
          (wallet) =>
              _AccountData(wallet: wallet, balanceCents: wallet.balanceCents),
        )
        .toList();

    return _HomeData(
      family: family,
      familyWalletId: familyAccounts.firstOrNull?.wallet.id,
      accounts: [...familyAccounts, ...memberAccounts],
      memberNames: memberNames,
      userName: userName,
    );
  }

  Future<void> _createFamilyWallet(Family family) async {
    setState(() {
      _isCreatingFamilyWallet = true;
    });
    try {
      await _apiService.createFamilyWallet(
        family.id,
        'Familienkonto ${family.name}',
      );
      if (!mounted) return;
      setState(() {
        _homeData = _loadHomeData();
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Familienkonto konnte nicht erstellt werden: $error'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isCreatingFamilyWallet = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_HomeData>(
      future: _homeData,
      builder: (context, snapshot) {
        final familyName = snapshot.data?.family?.name ?? 'Konten';
        return Scaffold(
          appBar: AppBar(title: Text(familyName)),
          body: _buildBody(snapshot),
        );
      },
    );
  }

  Widget _buildBody(AsyncSnapshot<_HomeData> snapshot) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Center(child: CircularProgressIndicator());
    }
    if (snapshot.hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Konten konnten nicht geladen werden: ${snapshot.error}'),
        ),
      );
    }

    final data = snapshot.data!;
    if (data.family == null) {
      return const Center(child: Text('Du bist keiner Familie zugeordnet.'));
    }
    // Greeting, accounts, optional family wallet setup, and the calendar as last item.
    final itemCount =
        data.accounts.length + (data.familyWalletId == null ? 1 : 0) + 2;
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: itemCount,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (index == 0) return _GreetingCard(name: data.userName);
        if (index == itemCount - 1) {
          return Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Calendar(familyId: data.family!.id),
          );
        }
        final i = index - 1; // index 0 is the greeting
        if (i >= data.accounts.length) {
          return Card(
            child: ListTile(
              leading: const Icon(Icons.family_restroom),
              title: const Text('Familienkonto einrichten'),
              subtitle: const Text(
                'Für diese Familie ist noch kein Familienkonto vorhanden.',
              ),
              trailing: _isCreatingFamilyWallet
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.add),
              onTap: _isCreatingFamilyWallet
                  ? null
                  : () => _createFamilyWallet(data.family!),
            ),
          );
        }

        final account = data.accounts[i];
        final isFamilyAccount = account.wallet.isFamily;
        final accountName = account.wallet.displayName(
          familyName: data.family?.name,
          memberNames: data.memberNames,
        );

        // Fallback: Wenn balanceCents null ist, setze es auf 0
        final balanceCents = account.balanceCents ?? 0;
        final balance = (balanceCents / 100)
            .toStringAsFixed(2)
            .replaceAll('.', ',');

        return Card(
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 8,
            ),
            leading: Icon(
              isFamilyAccount ? Icons.family_restroom : Icons.person,
            ),
            title: Text(accountName),
            trailing: Text('$balance €'),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => WalletDetailsScreen(
                    walletId: account.wallet.id,
                    familyWalletId: isFamilyAccount
                        ? null
                        : data.familyWalletId,
                    accountName: accountName,
                    isFamilyWallet: isFamilyAccount,
                    initialBalanceCents: balanceCents,
                    familyId: data.family?.id,
                    familyName: data.family?.name,
                    memberNames: data.memberNames,
                  ),
                ),
              ).then((_) {
                // Salden nach Rückkehr aktualisieren
                if (mounted) setState(() => _homeData = _loadHomeData());
              });
            },
          ),
        );
      },
    );
  }
}

class _HomeData {
  const _HomeData({
    required this.family,
    required this.accounts,
    this.familyWalletId,
    this.memberNames = const {},
    this.userName,
  });

  final Family? family;
  final String? familyWalletId;
  final List<_AccountData> accounts;
  final Map<String, String> memberNames;
  final String? userName;
}

class _AccountData {
  const _AccountData({required this.wallet, required this.balanceCents});

  final WalletAccount wallet;
  final int? balanceCents;
}

class _GreetingCard extends StatelessWidget {
  const _GreetingCard({this.name});

  final String? name;

  ({String title, String subtitle, IconData icon}) _greeting() {
    final h = DateTime.now().hour;
    final n = (name == null || name!.trim().isEmpty)
        ? ''
        : ', ${name!.trim().split(' ').first}';

    if (h < 5) {
      return (
        title: 'Noch wach$n? 🌙',
        subtitle: 'Mitternachts-Check der Finanzen?',
        icon: Icons.bedtime,
      );
    }
    if (h < 11) {
      return (
        title: 'Guten Morgen$n!',
        subtitle: 'Willkommen zurück – starte gut in den Tag.',
        icon: Icons.wb_twilight,
      );
    }
    if (h < 14) {
      return (
        title: 'Guten Mittag$n!',
        subtitle: 'Willkommen zurück – Zeit für eine Pause.',
        icon: Icons.wb_sunny,
      );
    }
    if (h < 18) {
      return (
        title: 'Guten Nachmittag$n!',
        subtitle: 'Willkommen zurück – hier ist dein Überblick.',
        icon: Icons.wb_sunny_outlined,
      );
    }
    if (h < 22) {
      return (
        title: 'Guten Abend$n!',
        subtitle: 'Willkommen zurück – schön, dass du da bist.',
        icon: Icons.nights_stay,
      );
    }
    return (
      title: 'Gute Nacht$n 🌙',
      subtitle: 'Noch kurz die Konten checken?',
      icon: Icons.bedtime,
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = _greeting();
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.primaryContainer,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 12,
        ),
        leading: Icon(g.icon, size: 32, color: scheme.onPrimaryContainer),
        title: Text(
          g.title,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: scheme.onPrimaryContainer,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          g.subtitle,
          style: TextStyle(color: scheme.onPrimaryContainer),
        ),
      ),
    );
  }
}
