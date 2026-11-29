import 'package:flutter/material.dart';
import '../models.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets.dart';
import 'chat_room_screen.dart';

class MatchesScreen extends StatelessWidget {
  const MatchesScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('My Flatmates', style: TextStyle(fontWeight: FontWeight.w800))),
        body: StreamBuilder<List<String>>(
          stream: Svc.matchedUids(),
          builder: (c, s) {
            if (!s.hasData) return const Center(child: CircularProgressIndicator(color: kTeal));
            if (s.data!.isEmpty) return const EmptyState(Icons.people_outline, 'No matches yet.\nKeep swiping in the Flatmates tab!');
            return ListView(children: [
              for (final id in s.data!)
                FutureBuilder<AppUser?>(
                  future: Svc.getUser(id),
                  builder: (c, u) => ListTile(
                    leading: Avatar(u.data?.photoUrl ?? '', u.data?.name ?? '?'),
                    title: Text(u.data?.name ?? '...', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(u.data?.occupation ?? ''),
                    trailing: const Icon(Icons.chat_bubble_outline, color: kTeal),
                    onTap: () async {
                      final chat = await Svc.openChat(id);
                      if (context.mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => ChatRoomScreen(chatId: chat, otherUid: id)));
                    },
                  ),
                ),
            ]);
          },
        ),
      );
}
