import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'firebase_options.dart';
import 'screens/main_shell.dart';
import 'screens/splash_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (e) {
    runApp(SetupErrorApp('$e'));
    return;
  }
  runApp(const FindMyStayApp());
}

/// Shown instead of a blank screen when Firebase has not been configured yet.
class SetupErrorApp extends StatelessWidget {
  final String error;
  const SetupErrorApp(this.error, {super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ListView(children: const [
                SizedBox(height: 40),
                Icon(Icons.settings_suggest, size: 56, color: kDark),
                SizedBox(height: 16),
                Text('Firebase is not configured yet', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                SizedBox(height: 12),
                Text('Run these in the project folder, then restart the app:\n\n'
                    'dart pub global activate flutterfire_cli\n'
                    'flutterfire configure\n\n'
                    'Pick your Firebase project and the platforms you want (Android first). '
                    'This generates lib/firebase_options.dart.',
                    style: TextStyle(height: 1.5)),
              ]),
            ),
          ),
        ),
      );
}

class FindMyStayApp extends StatelessWidget {
  const FindMyStayApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'FindMyStay',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: kDark),
          scaffoldBackgroundColor: Colors.white,
          appBarTheme: const AppBarTheme(
              backgroundColor: Colors.white,
              elevation: 0,
              scrolledUnderElevation: 0,
              foregroundColor: kInk),
        ),
        home: const AuthGate(),
      );
}

/// Shows the app when a user (registered or guest) exists, otherwise the splash flow.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
        stream: FirebaseAuth.instance.userChanges(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Scaffold(body: Center(child: CircularProgressIndicator(color: kTeal)));
          }
          return snap.data == null ? const SplashScreen() : const MainShell();
        },
      );
}
