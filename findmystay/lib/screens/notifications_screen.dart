import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/mobile_api.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets.dart';
import 'chat_room_screen.dart';
import 'matches_screen.dart';
import 'property_details_screen.dart';
import 'visits_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void dispose() {
    Svc.markNotificationsRead();
    super.dispose();
  }

  IconData _icon(String t) => switch (t) {
        'visit' => Icons.event,
        'message' => Icons.chat_bubble_outline,
        'match' || 'like' => Icons.favorite_border,
        'review' => Icons.star_border,
        'verification' => Icons.verified_outlined,
        _ => Icons.notifications_none,
      };

  Future<void> _open(Map<String, dynamic> n) async {
    final ref = (n['refId'] ?? '').toString();
    Widget? w;
    switch (n['type']) {
      case 'visit': w = const VisitsScreen();
      case 'match': w = const MatchesScreen();
      case 'review' || 'verification': if (ref.isNotEmpty) w = PropertyDetailsScreen(id: ref);
      case 'message':
        final parts = ref.split('_');
        if (parts.length >= 2) {
          final other = parts[0] == Svc.uid ? parts[1] : parts[0];
          w = ChatRoomScreen(chatId: ref, otherUid: other);
        }
    }
    if (w != null && mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => w!));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Notifications', style: TextStyle(fontWeight: FontWeight.w800))),
        body: Svc.isGuest
            ? const GuestPrompt('Sign in to get updates about visits, messages and matches.')
            : StreamBuilder<ApiQuerySnapshot>(
                stream: Svc.notifications(),
                builder: (c, s) {
                  if (!s.hasData) return const Center(child: CircularProgressIndicator(color: kTeal));
                  if (s.data!.docs.isEmpty) return const EmptyState(Icons.notifications_none, "You're all caught up.");
                  return ListView(children: [
                    for (final d in s.data!.docs)
                      Builder(builder: (_) {
                        final n = d.data();
                        final t = Svc.asDateTime(n['at']);
                        return ListTile(
                          tileColor: n['read'] == false ? kMintBg : null,
                          leading: CircleAvatar(backgroundColor: kMintBg, child: Icon(_icon('${n['type']}'), color: kDark)),
                          title: Text('${n['title']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text('${n['body']}'),
                          trailing: t == null ? null : Text(DateFormat('d MMM').format(t), style: const TextStyle(fontSize: 11, color: kGrey)),
                          onTap: () => _open(n),
                        );
                      }),
                  ]);
                },
              ),
      );
}
