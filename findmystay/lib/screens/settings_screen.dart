import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services.dart';
import '../widgets.dart';
import 'admin_screen.dart';

Future<void> openUrl(BuildContext c, String url) async {
  if (!await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication) &&
      c.mounted) toast(c, 'Could not open link.');
}

Future<void> logout(BuildContext context) async {
  await Svc.signOut();
  if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _delete(BuildContext context) async {
    final pass = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Delete account?'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(
              Svc.hasPassword
                  ? 'This permanently deletes your profile and listings. Enter your password to confirm.'
                  : 'This permanently deletes your profile and listings.'),
          if (Svc.hasPassword) TextField(
              controller: pass,
              obscureText: true,
              decoration: const InputDecoration(hintText: 'Password')),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Svc.deleteAccount(pass.text);
      if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } on FirebaseAuthException catch (e) {
      if (context.mounted)
        toast(
            context,
            e.code == 'wrong-password' || e.code == 'invalid-credential'
                ? 'Incorrect password.'
                : e.code == 'requires-recent-login'
                    ? 'For security, log out, log in again, then delete.'
                    : 'Could not delete account: ${e.code}');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: const Text('Settings',
                style: TextStyle(fontWeight: FontWeight.w800))),
        body: ListView(children: [
          FutureBuilder<bool>(
            future: Svc.isAdmin(),
            builder: (c, s) => s.data == true
                ? ListTile(
                    leading: const Icon(Icons.admin_panel_settings_outlined),
                    title: const Text('Admin: verification requests'),
                    onTap: () => Navigator.push(c,
                        MaterialPageRoute(builder: (_) => const AdminScreen())))
                : const SizedBox.shrink(),
          ),
          if (Svc.hasPassword)
            ListTile(
              leading: const Icon(Icons.lock_reset),
              title: const Text('Change password'),
              onTap: () async {
                await Svc.resetPassword(Svc.me!.email!);
                if (context.mounted)
                  toast(context, 'Reset link sent to ${Svc.me!.email}');
              },
            ),
          ListTile(
              leading: const Icon(Icons.help_outline),
              title: const Text('Help & Support'),
              onTap: () => openUrl(
                  context, 'mailto:$kSupportEmail?subject=Nesta%20support')),
          ListTile(
              leading: const Icon(Icons.privacy_tip_outlined),
              title: const Text('Privacy Policy'),
              onTap: () => openUrl(context, kPrivacyUrl)),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('About Us'),
            onTap: () => showAboutDialog(
                context: context,
                applicationName: 'Nesta',
                applicationVersion: '1.0.0',
                children: const [
                  Text('Find PGs, hostels, flats and compatible flatmates.')
                ]),
          ),
          const Divider(),
          ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text('Log Out', style: TextStyle(color: Colors.red)),
              onTap: () => logout(context)),
          if (!Svc.isGuest)
            ListTile(
                leading: const Icon(Icons.delete_forever, color: Colors.red),
                title: const Text('Delete account',
                    style: TextStyle(color: Colors.red)),
                onTap: () => _delete(context)),
        ]),
      );
}
