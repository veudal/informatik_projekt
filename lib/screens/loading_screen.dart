import 'dart:async';

import 'package:flutter/material.dart';
import 'package:informatik_projekt/screens/auth/login/login_screen.dart';
import 'package:informatik_projekt/screens/family/setup_screen.dart';
import 'package:informatik_projekt/screens/main_navigation.dart';
import 'package:informatik_projekt/services/api_service.dart';
import 'package:informatik_projekt/services/exceptions/session_expired_exception.dart';

class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  final ApiService _apiService = ApiService();
  Timer? _retryTimer;
  DateTime? _firstErrorTime;
  bool _snackbarShowing = false;

  @override
  void initState() {
    super.initState();
    _determineDestination();
  }

  Future<void> _determineDestination() async {
    // 1. Check session, restore if nessecary
    final bool loggedIn = await _apiService.restoreSession();

    if (!loggedIn) {
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
        );
      }
      return;
    }

    // 2. Check if user belongs to any family
    try {
      final families = await _apiService.getFamily();

      // Reset error tracking on success
      _firstErrorTime = null;
      _snackbarShowing = false;
      _retryTimer?.cancel();

      if (mounted) {
        if (families == null) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const SetupScreen()),
          );
        } else {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const MainNavigation()),
          );
        }
      }
    } on SessionExpiredException {
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
        );
      }
    } catch (e) {
      // Server or Network Error
      _handleNetworkError(e);
    }
  }

  void _handleNetworkError(Object e) {
    final now = DateTime.now();
    _firstErrorTime ??= now;

    // Show snackbar after 5 seconds of continuous errors
    if (now.difference(_firstErrorTime!) >= const Duration(seconds: 5) &&
        !_snackbarShowing) {
      _showErrorSnackbar(e);
    }

    // Retry after 3 seconds
    _retryTimer?.cancel();
    _retryTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        _determineDestination();
      }
    });
  }

  void _showErrorSnackbar(Object e) {
    _snackbarShowing = true;
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Bitte prüfe deine Internetverbindung oder warte, bis die Serverwartung abgeschlossen ist.\nFehler: $e',
          textAlign: TextAlign.center,
        ),
        duration: Duration(seconds: 10),
      ),
    );

    // Allow snackbar to be shown again after some time if error persists
    Future.delayed(const Duration(seconds: 15), () {
      if (mounted) {
        _snackbarShowing = false;
      }
    });
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}