import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets.dart';
import 'property_details_screen.dart';

class VisitsScreen extends StatelessWidget {
  const VisitsScreen({super.key});
  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Visits', style: TextStyle(fontWeight: FontWeight.w800)),
            bottom: const TabBar(labelColor: kDark, indicatorColor: kTeal, tabs: [Tab(text: 'My visits'), Tab(text: 'Requests for my listings')]),
          ),
          body: TabBarView(children: [_list(Svc.myVisits(), false), _list(Svc.visitRequests(), true)]),
        ),
      );

  Widget _list(Stream<List<Visit>> s, bool owner) => StreamBuilder<List<Visit>>(
        stream: s,
        builder: (c, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: kTeal));
          if (snap.data!.isEmpty) return EmptyState(Icons.event_busy, owner ? 'No visit requests yet.' : 'No visits booked yet.');
          return ListView(padding: const EdgeInsets.all(16), children: [
            for (final v in snap.data!)
              Card(
                elevation: 0, color: kField,
                child: ListTile(
                  onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => PropertyDetailsScreen(id: v.propertyId))),
                  title: Text(v.propertyTitle, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${owner ? '${v.seekerName} · ' : ''}${DateFormat('EEE, d MMM • h:mm a').format(v.when)}\n${v.status.toUpperCase()}'),
                  isThreeLine: true,
                  trailing: owner && v.status == 'pending'
                      ? Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(icon: const Icon(Icons.check_circle, color: kTeal), onPressed: () => Svc.setVisitStatus(v.id, 'confirmed')),
                          IconButton(icon: const Icon(Icons.cancel, color: Colors.red), onPressed: () => Svc.setVisitStatus(v.id, 'declined')),
                        ])
                      : !owner && (v.status == 'pending' || v.status == 'confirmed')
                          ? TextButton(onPressed: () => Svc.setVisitStatus(v.id, 'cancelled'), child: const Text('Cancel'))
                          : null,
                ),
              ),
          ]);
        },
      );
}
