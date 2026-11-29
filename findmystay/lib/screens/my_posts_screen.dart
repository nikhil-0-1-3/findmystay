import 'package:flutter/material.dart';
import '../models.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets.dart';
import 'create_post_screen.dart';
import 'roommate_post_screen.dart';

class MyPostsScreen extends StatelessWidget {
  const MyPostsScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('My Roommate Posts', style: TextStyle(fontWeight: FontWeight.w800))),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: kDark, foregroundColor: Colors.white, icon: const Icon(Icons.add), label: const Text('New post'),
          onPressed: () async {
            if (await canPublish(context, 'post for a roommate') && context.mounted) {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const CreatePostScreen()));
            }
          },
        ),
        body: Svc.isGuest
            ? const GuestPrompt('Sign in to post for a roommate.')
            : StreamBuilder<List<RoommatePost>>(
                stream: Svc.myPosts(),
                builder: (c, s) {
                  if (!s.hasData) return const Center(child: CircularProgressIndicator(color: kTeal));
                  if (s.data!.isEmpty) return const EmptyState(Icons.post_add, "You haven't posted yet.");
                  return ListView(padding: const EdgeInsets.only(bottom: 90), children: [
                    for (final p in s.data!)
                      ListTile(
                        leading: ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 56, height: 56, child: PropertyImage(p.allPhotos.isEmpty ? null : p.allPhotos.first))),
                        title: Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('${p.haveRoom ? 'Has a room' : 'Needs a room'} • ₹${p.rent} • ${p.active ? 'Live' : 'Hidden'}'),
                        trailing: Switch(value: p.active, activeColor: kTeal, onChanged: (v) => Svc.setPostActive(p.id, v)),
                        onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => RoommatePostScreen(post: p))),
                      ),
                  ]);
                },
              ),
      );
}
