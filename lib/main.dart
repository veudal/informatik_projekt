import 'package:birth_picker/birth_picker.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'screens/loading_screen.dart';

import 'firebase_options.dart';

import 'config/app_config.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('de_DE', null);

  final isSupportedPlatform =
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  if (isSupportedPlatform) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
  runApp(const MyApp());

  // Not awaited, so it doesn't block the UI
  if (isSupportedPlatform) _setupPushNotifications();
}

Future<void> _setupPushNotifications() async {
  try {
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      final token = await FirebaseMessaging.instance.getToken(
        vapidKey: kIsWeb ? AppConfig.vapidKey : null,
      );
      debugPrint('FCM TOKEN: $token');
    } else {
      debugPrint('FCM: user declined push permissions.');
    }
  } catch (e) {
    debugPrint('FCM error: $e');
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  static final BorderRadius _radius = BorderRadius.circular(12);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Familienfinanzen & Aufgaben',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
        tooltipTheme: const TooltipThemeData(waitDuration: Duration(days: 1)),
        fontFamily: GoogleFonts.getFont('Inter').fontFamily,
        // Alternative font: 'Plus Jakarta Sans'

        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: _radius),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
            ),
          ),
        ),

        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(borderRadius: _radius),
        ),
      ),
      home: const LoadingScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}