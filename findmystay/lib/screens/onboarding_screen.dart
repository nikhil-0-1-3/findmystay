import 'package:flutter/material.dart';
import '../theme.dart';
import 'auth_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int role = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Center(child: Image.asset('assets/images/onboarding_hero.png', fit: BoxFit.contain))),
              const Text('Find Your\nPerfect Stay',
                  style: TextStyle(fontSize: 32, height: 1.15, fontWeight: FontWeight.w800, color: kDark)),
              const SizedBox(height: 10),
              const Text('PGs, Hostels, Flats &\nCompatible Flatmates',
                  style: TextStyle(fontSize: 17, height: 1.35, color: kInk)),
              const SizedBox(height: 18),
              const Center(child: Text('Select Your Role', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
              const SizedBox(height: 12),
              Row(children: [
                _role(0, Icons.school, 'Student'),
                const SizedBox(width: 14),
                _role(1, Icons.work, 'Professional'),
              ]),
              const SizedBox(height: 16),
              PrimaryButton('Continue',
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => AuthScreen(role: role == 0 ? 'student' : 'professional', signup: true)))),
              const SizedBox(height: 20),
            ]),
          ),
        ),
      );

  Widget _role(int i, IconData icon, String label) => Expanded(
        child: GestureDetector(
          onTap: () => setState(() => role = i),
          child: Container(
            height: 76,
            decoration: BoxDecoration(
              color: role == i ? kMintBg : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: role == i ? kTeal : const Color(0xFFE4E9EC), width: 1.4),
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, color: kDark),
              const SizedBox(height: 6),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w600, color: kInk)),
            ]),
          ),
        ),
      );
}
