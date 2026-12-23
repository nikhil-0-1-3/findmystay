import 'dart:ui';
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
    await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform);
  } catch (e) {
    runApp(SetupErrorApp('$e'));
    return;
  }
  // Any button whose request fails now says so instead of doing nothing.
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Unhandled error: $error\n$stack');
    _messenger.currentState?.showSnackBar(const SnackBar(
        content: Text('That did not work. Check your connection and try again.')));
    return true;
  };
  runApp(const NestaApp());
}

final _messenger = GlobalKey<ScaffoldMessengerState>();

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
                Text('Firebase is not configured yet',
                    style:
                        TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                SizedBox(height: 12),
                Text(
                    'Run these in the project folder, then restart the app:\n\n'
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

class NestaApp extends StatelessWidget {
  const NestaApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Nesta',
        scaffoldMessengerKey: _messenger,
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: kDark),
          // screens are see-through so the background image shows behind them
          scaffoldBackgroundColor: Colors.transparent,
          pageTransitionsTheme: PageTransitionsTheme(builders: {
            for (final p in TargetPlatform.values)
              p: _Backdrop(p == TargetPlatform.iOS || p == TargetPlatform.macOS
                  ? const CupertinoPageTransitionsBuilder()
                  : const ZoomPageTransitionsBuilder()),
          }),
          appBarTheme: const AppBarTheme(
              backgroundColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              foregroundColor: kInk),
        ),
        home: const AuthGate(),
      );
}

/// Paints the watermark behind each page, so it never covers any content.
class _Backdrop extends PageTransitionsBuilder {
  const _Backdrop(this.base);
  final PageTransitionsBuilder base;

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context,
          Animation<double> animation, Animation<double> secondaryAnimation, Widget child) =>
      base.buildTransitions(
        route,
        context,
        animation,
        secondaryAnimation,
        DecoratedBox(
          decoration: const BoxDecoration(
            color: Colors.white,
            image: DecorationImage(
              image: AssetImage('assets/images/watermark.png'),
              fit: BoxFit.cover,
              opacity: 0.35, // raise for a stronger background
            ),
          ),
          child: child,
        ),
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
            return const Scaffold(
                body: Center(child: CircularProgressIndicator(color: kTeal)));
          }
          final user = snap.data;
          return user == null
              ? const SplashScreen()
              : MainShell(key: ValueKey('${user.uid}-${user.isAnonymous}'));
        },
      );
}
