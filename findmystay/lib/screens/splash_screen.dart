import 'package:flutter/material.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets.dart';
import 'onboarding_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool busy = false;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF0A3F42),
                  Color(0xFF0E5C5A),
                  Color(0xFF0A4A4C)
                ]),
          ),
          child: SafeArea(
            child: Column(children: [
              const SizedBox(height: 56),
              const Logo(size: 64),
              const SizedBox(height: 8),
              const Text('Nesta',
                  style: TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.w800,
                      color: Colors.white)),
              const SizedBox(height: 14),
              const Text('Your next home\nis closer than you think.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Colors.white, fontSize: 17, height: 1.35)),
              const SizedBox(height: 16),
              Expanded(
                child: ShaderMask(
                  shaderCallback: (r) => const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black,
                        Colors.black,
                        Colors.transparent
                      ],
                      stops: [
                        0,
                        .25,
                        .8,
                        1
                      ]).createShader(r),
                  blendMode: BlendMode.dstIn,
                  child: Image.asset('assets/images/splash_bg.png',
                      width: double.infinity, fit: BoxFit.cover),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                child: PrimaryButton('Get Started',
                    color: kMint,
                    fg: kDark,
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const OnboardingScreen()))),
              ),
              TextButton(
                onPressed: busy
                    ? null
                    : () async {
                        setState(() => busy = true);
                        try {
                          await Svc.guest(); // AuthGate switches to the app
                        } catch (_) {
                          if (mounted)
                            toast(context,
                                'Could not continue as guest. Check your connection.');
                        }
                        if (mounted) setState(() => busy = false);
                      },
                child: Text(busy ? 'Please wait...' : 'Browse as Guest',
                    style: const TextStyle(
                        color: Colors.white,
                        decoration: TextDecoration.underline)),
              ),
              const SizedBox(height: 12),
            ]),
          ),
        ),
      );
}
