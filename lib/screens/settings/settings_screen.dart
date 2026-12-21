import 'package:flutter/material.dart';
import 'package:informatik_projekt/screens/auth/login/login_screen.dart';
import 'package:informatik_projekt/screens/family/setup_screen.dart';
import 'package:informatik_projekt/screens/settings/profile/profile_screen.dart';
import 'package:informatik_projekt/screens/settings/family/invitation_screen.dart';
import 'package:informatik_projekt/services/api_service.dart';
import 'package:informatik_projekt/services/exceptions/session_expired_exception.dart';
import 'package:informatik_projekt/version.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:informatik_projekt/widgets/copyable_tile.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isLeaving = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(
        children: [
          const SizedBox(height: 20),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Einstellungen',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 20),
          _buildSectionTitle('Konto'),
          _buildSettingsTile(
            icon: Icons.person_outline,
            title: 'Profil',
            subtitle: 'Kontodetails verwalten',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ProfileScreen()),
              );
            },
          ),
          _buildSettingsTile(
            icon: Icons.notifications_none,
            title: 'Benachrichtigungen',
            subtitle: 'Alarme steuern',
            onTap: () {},
          ),
          const Divider(),
          _buildSectionTitle('Familie'),
          _buildSettingsTile(
            icon: Icons.person_add_alt,
            title: 'Familienmitglied einladen',
            subtitle: 'Erweitere deine Armee',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const InvitationScreen(),
                ),
              );
            },
          ),
          const Divider(),
          _buildSectionTitle('Anwendung'),
          _buildSettingsTile(
            icon: Icons.info_outline,
            title: 'Über',
            subtitle: 'Version $appVersion\nCommit $appHash',
            showChevron: false,
            onTap: () => copyToClipboard(
              context,
              'Version $appVersion\nCommit $appHash',
              message: 'Version & Commit kopiert',
            ),
          ),
          _buildSettingsTile(
            icon: Icons.help_outline,
            title: 'Hilfe & Support',
            subtitle: 'Unterstützung erhalten',
            showChevron: false,
            onTap: () => launchUrl(
              Uri.parse('https://github.com/veudal/informatik_projekt'),
              mode: LaunchMode.externalApplication,
            ),
          ),
          const SizedBox(height: 16),
          const Divider(),
          _buildSettingsTile(
            icon: Icons.group_remove_outlined,
            title: 'Familie verlassen',
            subtitle: 'Du kannst später per Einladungscode wieder beitreten',
            destructive: true,
            loading: _isLeaving,
            onTap: _isLeaving ? null : _showLeaveConfirmation,
          ),
          _buildSettingsTile(
            icon: Icons.logout,
            title: 'Abmelden',
            subtitle: 'Von diesem Gerät abmelden',
            destructive: true,
            onTap: _showLogoutConfirmation,
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Future<void> _showLogoutConfirmation() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Abmelden',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: const Text(
            'Bist du dir sicher, dass du dich abmelden möchtest?',
          ),
          actions: <Widget>[
            TextButton(
              child: const Text(
                'Abbrechen',
                style: TextStyle(color: Colors.indigo),
              ),
              onPressed: () => Navigator.pop(dialogContext, false),
            ),
            TextButton(
              child: const Text(
                'Abmelden',
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    await ApiService().logout();

    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    }
  }

  Future<void> _showLeaveConfirmation() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Familie verlassen',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: const Text(
            'Bist du dir sicher, dass du diese Familie verlassen möchtest? '
            'Du kannst später über einen Einladungscode wieder beitreten.',
          ),
          actions: <Widget>[
            TextButton(
              child: const Text(
                'Abbrechen',
                style: TextStyle(color: Colors.indigo),
              ),
              onPressed: () => Navigator.pop(dialogContext, false),
            ),
            TextButton(
              child: const Text(
                'Verlassen',
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
            ),
          ],
        );
      },
    );

    if (confirmed == true) await _leave();
  }

  Future<void> _leave() async {
    setState(() => _isLeaving = true);

    try {
      await ApiService().leaveFamily();
    } on SessionExpiredException {
      // The session was already logged out by the API service.
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (_) => false,
        );
      }
      return;
    } catch (error) {
      if (mounted) {
        setState(() => _isLeaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Familie konnte nicht verlassen werden. $error'),
          ),
        );
      }
      return;
    }

    // The membership ended: drop the stale stack and let the user join or
    // create a family again, just like after the splash screen.
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Du hast die Familie verlassen.')),
      );
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const SetupScreen()),
        (_) => false,
      );
    }
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Colors.grey[600],
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
    bool destructive = false,
    bool loading = false,
    bool showChevron = true,
  }) {
    final color = destructive ? Colors.red : Colors.indigo;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0),
      child: ListTile(
        leading: loading
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(icon, color: color),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w500,
            color: destructive ? Colors.red : null,
          ),
        ),
        subtitle: Text(subtitle),
        trailing: (destructive || !showChevron)
            ? null
            : const Icon(Icons.chevron_right, size: 20),
        enabled: onTap != null,
        onTap: onTap,
      ),
    );
  }
}
