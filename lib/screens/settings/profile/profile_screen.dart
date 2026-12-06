import 'package:flutter/material.dart';
import 'package:informatik_projekt/services/api_service.dart';
import 'package:informatik_projekt/widgets/copyable_tile.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final ApiService _apiService = ApiService();
  Map<String, dynamic>? _me;
  String? _familyName;
  String? _error;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final me = await _apiService.getMe();
      String? familyName;
      if (me['familyId'] != null) {
        familyName = (await _apiService.getFamily())?.name;
      }
      if (!mounted) return;
      setState(() {
        _me = me;
        _familyName = familyName;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  String _formatDate(String? iso) {
    final d = iso == null ? null : DateTime.tryParse(iso);
    if (d == null) return '–';
    return '${d.day.toString().padLeft(2, '0')}.'
        '${d.month.toString().padLeft(2, '0')}.${d.year}';
  }

  int? _age(String? iso) {
    final d = iso == null ? null : DateTime.tryParse(iso);
    if (d == null) return null;
    final now = DateTime.now();
    var age = now.year - d.year;
    if (now.month < d.month || (now.month == d.month && now.day < d.day)) age--;
    return age;
  }

  String _roleLabel(String? role) {
    switch (role) {
      case 'admin':
        return 'Admin';
      case 'child':
        return 'Kind';
      case 'parent':
        return 'Elternteil';
      default:
        return role ?? '–';
    }
  }

  String _val(String? s) => (s == null || s.trim().isEmpty) ? '–' : s;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Profil',
          style: TextStyle(
            fontFamily: 'Inter',
          ), // or 'Inter', 'Arial', 'sans-serif'
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: const Text('Erneut versuchen'),
              ),
            ],
          ),
        ),
      );
    }

    final me = _me!;
    final displayName = _val(me['displayName']?.toString());
    final birthIso = me['birthDate']?.toString();
    final age = _age(birthIso);
    final birthDate = _formatDate(birthIso);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          const SizedBox(height: 8),
          Center(
            child: CircleAvatar(
              radius: 44,
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              child: Text(
                displayName == '–' ? '?' : displayName[0].toUpperCase(),
                style: const TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              displayName,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 4),
          Center(child: Chip(label: Text(_roleLabel(me['role']?.toString())))),
          const SizedBox(height: 16),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                CopyableTile(
                  icon: Icons.email_outlined,
                  label: 'E-Mail',
                  value: _val(me['email']?.toString()),
                ),
                const Divider(height: 1),
                CopyableTile(
                  icon: Icons.badge_outlined,
                  label: 'Vorname',
                  value: _val(me['firstName']?.toString()),
                ),
                const Divider(height: 1),
                CopyableTile(
                  icon: Icons.badge_outlined,
                  label: 'Nachname',
                  value: _val(me['lastName']?.toString()),
                ),
                const Divider(height: 1),
                CopyableTile(
                  icon: Icons.person_outline,
                  label: 'Anzeigename',
                  value: displayName,
                ),
                const Divider(height: 1),
                CopyableTile(
                  icon: Icons.family_restroom,
                  label: 'Familie',
                  value: _val(_familyName),
                ),
                const Divider(height: 1),
                CopyableTile(
                  icon: Icons.cake_outlined,
                  label: 'Geburtsdatum',
                  value: age == null ? birthDate : '$birthDate ($age Jahre)',
                  copyText: birthDate,
                ),
                const Divider(height: 1),
                CopyableTile(
                  icon: Icons.badge_outlined,
                  label: 'Nutzer-ID',
                  value: _val(me['id']?.toString()),
                ),
                const Divider(height: 1),
                if (me['familyId'] != null) ...[
                  CopyableTile(
                    icon: Icons.fingerprint,
                    label: 'Familien-ID',
                    value: _val(me['familyId']?.toString()),
                  ),
                  const Divider(height: 1),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
