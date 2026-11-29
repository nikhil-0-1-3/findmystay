import 'package:flutter/material.dart';
import '../services/mobile_api.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets.dart';
import 'property_details_screen.dart';

class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Saved Properties', style: TextStyle(fontWeight: FontWeight.w800))),
        body: StreamBuilder<ApiQuerySnapshot>(
          stream: Svc.saved(),
          builder: (c, s) {
            if (!s.hasData) return const Center(child: CircularProgressIndicator(color: kTeal));
            if (s.data!.docs.isEmpty) return const EmptyState(Icons.favorite_border, 'Nothing saved yet.\nTap the heart on any listing.');
            return ListView(children: [
              for (final d in s.data!.docs)
                ListTile(
                  leading: ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 60, height: 60, child: PropertyImage(d['photo']))),
                  title: Text(d['title'], style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${d['locality']} • ₹${d['rent']}/month'),
                  trailing: IconButton(icon: const Icon(Icons.favorite, color: Colors.red), onPressed: () => Svc.toggleSavedId(d.id, false)),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PropertyDetailsScreen(id: d.id))),
                ),
            ]);
          },
        ),
      );
}
