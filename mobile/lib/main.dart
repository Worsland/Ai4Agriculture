import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'firebase_options.dart';
import 'screens/auth_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Object? startupError;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } on FirebaseException catch (error) {
    startupError = error;
  } on UnsupportedError catch (error) {
    startupError = error;
  }
  runApp(TpiotApp(startupError: startupError));
}

class TpiotApp extends StatelessWidget {
  const TpiotApp({super.key, this.startupError});

  final Object? startupError;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: accentGreen,
      brightness: Brightness.dark,
      surface: panelBackground,
    );
    return MaterialApp(
      title: 'Agriculture intelligente',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: appBackground,
        cardTheme: const CardThemeData(
          color: panelBackground,
          margin: EdgeInsets.zero,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: appBackground,
          foregroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: panelBackground,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      home: startupError == null
          ? const AuthGate()
          : StartupFailureScreen(error: startupError!),
    );
  }
}

class StartupFailureScreen extends StatelessWidget {
  const StartupFailureScreen({super.key, required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_outlined,
                size: 48,
                color: accentGreen,
              ),
              const SizedBox(height: 16),
              Text(
                'Configuration Firebase indisponible',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'Vérifiez la configuration FlutterFire et relancez l’application.',
                textAlign: TextAlign.center,
                style: TextStyle(color: mutedText),
              ),
              const SizedBox(height: 12),
              SelectableText(
                error.toString(),
                textAlign: TextAlign.center,
                style: const TextStyle(color: mutedText, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
