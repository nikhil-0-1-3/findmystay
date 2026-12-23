import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets.dart';
import 'phone_auth_screen.dart';

class AuthScreen extends StatefulWidget {
  final String role;
  final bool signup;
  const AuthScreen({super.key, this.role = 'student', this.signup = false});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  late bool signup = widget.signup;
  late String role = widget.role;
  bool busy = false;
  final name = TextEditingController(),
      email = TextEditingController(),
      pass = TextEditingController();

  String _err(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Enter a valid email address.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'email-already-in-use':
      case 'credential-already-in-use':
        return 'An account with this email already exists. Try logging in.';
      case 'weak-password':
        return 'Password must be at least 6 characters.';
      case 'network-request-failed':
        return 'No internet connection.';
      case 'too-many-requests':
        return 'Too many attempts. Try again later.';
      default:
        return e.message ?? 'Authentication failed.';
    }
  }

  Future<void> _submit() async {
    final e = email.text.trim(), p = pass.text, n = name.text.trim();
    if (e.isEmpty || p.isEmpty || (signup && n.isEmpty)) {
      return toast(context, 'Please fill in all fields.');
    }
    setState(() => busy = true);
    try {
      signup ? await Svc.signUp(n, e, p, role) : await Svc.signIn(e, p);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } on FirebaseAuthException catch (ex) {
      if (mounted) toast(context, _err(ex));
    } catch (_) {
      if (mounted) toast(context, 'Something went wrong. Please try again.');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _google() async {
    setState(() => busy = true);
    try {
      await Svc.signInGoogle();
      if (mounted && !Svc.isGuest) {
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
    } on FirebaseAuthException catch (ex) {
      if (mounted) toast(context, _err(ex));
    } catch (_) {
      if (mounted) toast(context, 'Google sign-in failed. Please try again.');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _forgot() async {
    final e = email.text.trim();
    if (e.isEmpty) return toast(context, 'Enter your email first.');
    try {
      await Svc.resetPassword(e);
      if (mounted) toast(context, 'Password reset link sent to $e');
    } on FirebaseAuthException catch (ex) {
      if (mounted) toast(context, _err(ex));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: SafeArea(
          child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              children: [
                const Center(child: Logo(size: 44, color: kDark)),
                const SizedBox(height: 10),
                Text(signup ? 'Create your account' : 'Welcome back',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: kDark)),
                const SizedBox(height: 22),
                if (signup) ...[
                  tf(name, 'Full name'),
                  PillSelect(const ['Student', 'Professional'],
                      initial: role == 'student' ? 0 : 1,
                      onChanged: (i) =>
                          role = i == 0 ? 'student' : 'professional'),
                  const SizedBox(height: 14),
                ],
                tf(email, 'Email', kb: TextInputType.emailAddress),
                tf(pass, 'Password', obscure: true),
                if (!signup)
                  Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                          onPressed: _forgot,
                          child: const Text('Forgot password?'))),
                const SizedBox(height: 6),
                busy
                    ? const Center(
                        child: CircularProgressIndicator(color: kTeal))
                    : PrimaryButton(signup ? 'Sign up' : 'Log in',
                        onTap: _submit),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: busy ? null : _google,
                  icon: const Icon(Icons.g_mobiledata, size: 30),
                  label: const Text('Continue with Google'),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16))),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: busy
                      ? null
                      : () {
                          if (signup && name.text.trim().isEmpty) {
                            return toast(context, 'Enter your full name first.');
                          }
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => PhoneAuthScreen(
                                      name: signup ? name.text.trim() : '',
                                      role: role)));
                        },
                  icon: const Icon(Icons.phone_android),
                  label: const Text('Continue with phone (OTP)'),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16))),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => setState(() => signup = !signup),
                  child: Text(signup
                      ? 'Already have an account? Log in'
                      : "New here? Create an account"),
                ),
              ]),
        ),
      );
}
