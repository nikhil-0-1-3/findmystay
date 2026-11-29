import 'package:flutter/material.dart';
import '../services/mobile_api.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets.dart';
import 'property_details_screen.dart';

/// Visible only to users with the `admin` custom claim (see functions/grant_admin.js).
class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  Future<void> _decide(BuildContext c, String pid, bool ok) async {
    try {
      await Svc.reviewVerification(pid, ok);
      if (c.mounted) toast(c, ok ? 'Listing verified' : 'Request declined');
    } catch (_) {
      if (c.mounted) toast(c, 'Action failed. Check Firestore access and admin status.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Verification requests', style: TextStyle(fontWeight: FontWeight.w800))),
        body: StreamBuilder<ApiQuerySnapshot>(
          stream: Svc.verificationRequests(),
          builder: (c, s) {
            if (s.hasError) return const EmptyState(Icons.lock_outline, 'Admin access required.');
            if (!s.hasData) return const Center(child: CircularProgressIndicator(color: kTeal));
            if (s.data!.docs.isEmpty) return const EmptyState(Icons.verified_outlined, 'No pending requests.');
            return ListView(children: [
              for (final d in s.data!.docs)
                ListTile(
                  title: Text('${d['title']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Tap to inspect the listing'),
                  onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => PropertyDetailsScreen(id: d.id))),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(icon: const Icon(Icons.check_circle, color: kTeal), onPressed: () => _decide(c, d.id, true)),
                    IconButton(icon: const Icon(Icons.cancel, color: Colors.red), onPressed: () => _decide(c, d.id, false)),
                  ]),
                ),
            ]);
          },
        ),
      );
}
