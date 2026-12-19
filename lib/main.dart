import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'auth/auth_gate.dart';
import 'core/api_client.dart';
import 'core/app_theme.dart';
import 'firebase_options.dart';
import 'security/app_lock.dart';
import 'security/app_lock_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // google-services.json can create the default Firebase app on Android, so only initialise when there is none.
  if (Firebase.apps.isEmpty) {
    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    } on FirebaseException catch (e) {
      if (e.code != 'duplicate-app') rethrow;
    }
  }
  await ApiClient.I.init();
  await ThemeController.I.load();
  try {
    await AppLock.init();
  } catch (_) {}
  runApp(const AdminApp());
}

class AdminApp extends StatelessWidget {
  const AdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    final t = ThemeController.I;
    return ListenableBuilder(
      listenable: t,
      builder: (context, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Aviraxo Admin',
        theme: t.build(Brightness.light),
        darkTheme: t.build(Brightness.dark),
        themeMode: t.mode,
        builder: (context, child) => AppLockGate(child: child ?? const SizedBox.shrink()),
        home: const AuthGate(),
      ),
    );
  }
}
