import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models.dart';
import '../services/mobile_api.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets.dart';
import 'chat_room_screen.dart';

class ChatsScreen extends StatelessWidget {
  const ChatsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    if (Svc.isGuest) return const SafeArea(child: GuestPrompt('Sign in to chat with owners and flatmates.'));
    return SafeArea(
      child: Column(children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 14, 20, 8),
          child: Align(alignment: Alignment.centerLeft, child: Text('Chats', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
        ),
        Expanded(
          child: StreamBuilder<List<ApiDocument>>(
            stream: Svc.chats(),
            builder: (c, s) {
              if (!s.hasData) return const Center(child: CircularProgressIndicator(color: kTeal));
              if (s.data!.isEmpty) return const EmptyState(Icons.chat_bubble_outline, 'No conversations yet.\nOpen a listing and tap Chat to start.');
              return ListView(children: [for (final d in s.data!) _tile(context, d)]);
            },
          ),
        ),
      ]),
    );
  }

  Widget _tile(BuildContext context, ApiDocument d) {
    final m = d.data();
    final other = Svc.otherOf(m);
    final t = Svc.asDateTime(m['lastTime']);
    final unread = Svc.isUnread(m);
    return FutureBuilder<AppUser?>(
      future: Svc.getUser(other),
      builder: (c, s) {
        final name = s.data?.name ?? 'User';
        final title = (m['propertyTitle'] ?? '').toString();
        return ListTile(
          leading: Avatar(s.data?.photoUrl ?? '', name),
          title: Row(children: [Expanded(child: Text(name, style: TextStyle(fontWeight: unread ? FontWeight.w900 : FontWeight.w700))), if (unread) const CircleAvatar(radius: 5, backgroundColor: kTeal)]),
          subtitle: Text('${title.isEmpty ? '' : '$title · '}${m['lastMessage']}', maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: t == null ? null : Text(DateFormat(t.day == DateTime.now().day ? 'h:mm a' : 'd MMM').format(t), style: const TextStyle(fontSize: 11, color: kGrey)),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatRoomScreen(chatId: d.id, otherUid: other, title: title))),
        );
      },
    );
  }
}
