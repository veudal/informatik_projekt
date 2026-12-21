import 'package:flutter/material.dart';
import 'package:informatik_projekt/screens/auth/login/login_screen.dart';
import 'package:informatik_projekt/screens/family/setup_screen.dart';
import 'package:informatik_projekt/services/api_service.dart';
import 'package:informatik_projekt/services/exceptions/session_expired_exception.dart';

/// Asks for confirmation, removes the user from their family and returns
/// to the family setup screen.
class LeaveFamilyButton extends StatefulWidget {
  const LeaveFamilyButton({super.key});

  @override
  State<LeaveFamilyButton> createState() => _LeaveFamilyButtonState();
}

class _LeaveFamilyButtonState extends State<LeaveFamilyButton> {
  bool _isLeaving = false;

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

  @override
  Widget build(BuildContext context) {
    return Center(
      child: OutlinedButton.icon(
        onPressed: _isLeaving ? null : _showLeaveConfirmation,
        icon: _isLeaving
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.exit_to_app, color: Colors.red),
        label: const Text(
          'Familie verlassen',
          style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.red,
          side: BorderSide(color: _isLeaving ? Colors.grey : Colors.red),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
    );
  }
}