import 'package:flutter/material.dart';
import '../models.dart';
import '../services/mobile_api.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets.dart';
import 'property_details_screen.dart';

class MyListingsScreen extends StatelessWidget {
  const MyListingsScreen({super.key});

  Future<void> _verify(BuildContext c, Property p) async {
    try {
      await Svc.requestVerification(p.id, p.title);
      if (c.mounted) toast(c, 'Verification requested. We will review your listing.');
    } catch (_) {
      if (c.mounted) toast(c, 'Could not send request.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('My Listings', style: TextStyle(fontWeight: FontWeight.w800))),
        floatingActionButton: FloatingActionButton.extended(
            backgroundColor: kDark, foregroundColor: Colors.white,
            onPressed: () => openListProperty(context), icon: const Icon(Icons.add), label: const Text('New listing')),
        body: StreamBuilder<List<Property>>(
          stream: Svc.myListings(),
          builder: (c, s) {
            if (!s.hasData) return const Center(child: CircularProgressIndicator(color: kTeal));
            if (s.data!.isEmpty) return const EmptyState(Icons.apartment, "You haven't listed anything yet.");
            return ListView(padding: const EdgeInsets.fromLTRB(12, 4, 12, 90), children: [
              for (final p in s.data!)
                Card(
                  elevation: 0, color: kField, margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 60, height: 60, child: PropertyImage(p.photos.isEmpty ? null : p.photos.first))),
                        title: Text(p.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('₹${p.rent}/month • ${p.active ? 'Live' : 'Hidden'}${p.verified ? ' • Verified' : ''}'),
                        onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => PropertyDetailsScreen(id: p.id))),
                        trailing: Switch(value: p.active, activeColor: kTeal, onChanged: (v) => Svc.setActive(p.id, v)),
                      ),
                      Row(children: [
                        TextButton.icon(onPressed: () => openListProperty(context, edit: p), icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('Edit')),
                        if (!p.verified)
                          StreamBuilder<ApiDocument>(
                            stream: Svc.myVerification(p.id),
                            builder: (c, v) {
                              final st = v.data?.exists == true ? v.data!['status'] : null;
                              return st == 'pending'
                                  ? const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('Verification pending', style: TextStyle(fontSize: 12, color: kGrey)))
                                  : TextButton.icon(onPressed: () => _verify(c, p), icon: const Icon(Icons.verified_outlined, size: 18), label: Text(st == 'rejected' ? 'Request again' : 'Get verified'));
                            },
                          ),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                          onPressed: () async {
                            if (await confirmDialog(c, 'Delete listing?', 'This cannot be undone.', 'Delete')) Svc.deleteProperty(p.id);
                          },
                        ),
                      ]),
                    ]),
                  ),
                ),
            ]);
          },
        ),
      );
}
