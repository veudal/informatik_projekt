import 'dart:async';

import 'package:flutter/material.dart';
import 'package:informatik_projekt/screens/auth/login/login_screen.dart';
import 'package:informatik_projekt/screens/family/setup_screen.dart';
import 'package:informatik_projekt/screens/main_navigation.dart';
import 'package:informatik_projekt/services/api_service.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

enum _Destination { login, setup, mainNavigation }

class _SplashScreenState extends State<SplashScreen> {
  final ApiService _apiService = ApiService();
  late Future<_Destination> destinationFuture;

  @override
  void initState() {
    super.initState();
    destinationFuture = _determineDestination();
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

    try {
      final families = await _apiService.getFamily();

      if (families == null) {
        return _Destination.setup;
      } else {
        return _Destination.mainNavigation;
      }
    } on SessionExpiredException {
      return _Destination.login;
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
    return Scaffold(
      body: FutureBuilder(
        future: destinationFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done) {
            if (snapshot.hasData) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  switch (snapshot.data) {
                    case _Destination.login:
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(builder: (_) => const LoginScreen()),
                      );
                      break;
                    case _Destination.setup:
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(builder: (_) => const SetupScreen()),
                      );
                      break;
                    case _Destination.mainNavigation:
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(
                          builder: (_) => const MainNavigation(),
                        ),
                      );
                      break;
                    case null:
                  }
                }
              });
            }

            if (snapshot.hasError) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 48,
                  children: [
                    Icon(Icons.wifi_off, size: 48),
                    Text(
                      'Bitte prüfen Sie Ihre Internetverbindung oder warten Sie, bis die Serverwartung abgeschlossen ist.',
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        setState(() {
                          destinationFuture = Future.delayed(
                            Duration(milliseconds: 250),
                          ).then((_) => _determineDestination());
                        });
                      },
                      icon: const Icon(Icons.refresh, color: Colors.blueGrey),
                      label: const Text(
                        'Refresh',
                        style: TextStyle(
                          color: Colors.blueGrey,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.blueGrey,
                        side: const BorderSide(color: Colors.blueGrey),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }
          }

          return Center(child: CircularProgressIndicator());
        },
      ),
    );
  }
}
