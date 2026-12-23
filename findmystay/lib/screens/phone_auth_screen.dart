import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services.dart';
import '../services/mobile_api.dart';
import '../theme.dart';
import '../widgets.dart';

/// Log in or sign up with a mobile number and SMS code.
class PhoneAuthScreen extends StatefulWidget {
  final String name, role;
  const PhoneAuthScreen({super.key, this.name = '', this.role = 'student'});
  @override
  State<PhoneAuthScreen> createState() => _PhoneAuthScreenState();
}

class _PhoneAuthScreenState extends State<PhoneAuthScreen> {
  final phone = TextEditingController(), code = TextEditingController();
  String? _requestId;
  bool busy = false, sent = false;

  @override
  void dispose() {
    phone.dispose();
    code.dispose();
    super.dispose();
  }

  void _fail(Object e) {
    debugPrint('Phone login failed: $e');
    if (!mounted) return;
    setState(() => busy = false);
    toast(context,
        e is MobileApiException ? e.message : 'Could not connect. Try again.');
  }

  Future<void> _send() async {
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(phone.text.trim())) {
      return toast(context, 'Enter a valid 10-digit mobile number.');
    }
    setState(() => busy = true);
    try {
      final r = await MobileApi.public('/otp/send', {'phone': phone.text.trim()});
      _requestId = r['requestId'] as String;
      if (mounted) {
        setState(() {
          sent = true;
          busy = false;
        });
      }
    } catch (e) {
      _fail(e);
    }
  }

  Future<void> _verify() async {
    final otp = code.text.trim();
    if (otp.length != 6) return toast(context, 'Enter the 6-digit OTP.');
    setState(() => busy = true);
    final User user;
    try {
      final r = await MobileApi.public('/otp/verify',
          {'phone': phone.text.trim(), 'requestId': _requestId, 'code': otp});
      user = (await FirebaseAuth.instance
              .signInWithCustomToken(r['token'] as String))
          .user!;
    } catch (e) {
      return _fail(e);
    }
    await _finish(user);
  }

  Future<void> _finish(User user) async {
    final name = widget.name;
    final isNew = (user.displayName ?? '').isEmpty && name.isNotEmpty;
    try {
      if (isNew) await user.updateDisplayName(name);
      await user.getIdToken(true);
      await MobileApi.post('/profile/ensure', {'name': user.displayName ?? name});
      if (isNew) {
        await MobileApi.patch('/profile', {'name': name, 'role': widget.role});
      }
    } catch (e) {
      debugPrint('Could not synchronize phone profile: $e');
    }
    if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Continue with phone')),
        body: ListView(padding: const EdgeInsets.all(24), children: [
          TextField(
            controller: phone,
            enabled: !sent && !busy,
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            decoration: const InputDecoration(labelText: 'Mobile number', prefixText: '+91 '),
          ),
          if (sent) ...[
            const SizedBox(height: 14),
            TextField(
              controller: code,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: const InputDecoration(labelText: '6-digit OTP'),
            ),
          ],
          const SizedBox(height: 20),
          if (busy)
            const Center(child: CircularProgressIndicator(color: kTeal))
          else ...[
            PrimaryButton(sent ? 'Verify OTP' : 'Send OTP', onTap: sent ? _verify : _send),
            if (sent)
              TextButton(
                onPressed: () => setState(() {
                  sent = false;
                  code.clear();
                }),
                child: const Text('Change number or resend'),
              ),
          ],
        ]),
      );
}
