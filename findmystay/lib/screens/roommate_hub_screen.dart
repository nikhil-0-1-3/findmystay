import 'package:flutter/material.dart';
import '../location.dart';
import '../models.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets.dart';
import 'create_post_screen.dart';
import 'flatmate_screen.dart';
import 'my_posts_screen.dart';
import 'roommate_post_screen.dart';

/// Roommates tab: "Posts" (rooms offered / rooms wanted, with photos) and "Discover" (swipe matching).
class RoommateHubScreen extends StatelessWidget {
  const RoommateHubScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          backgroundColor: Colors.white,
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: kDark, foregroundColor: Colors.white,
            icon: const Icon(Icons.add), label: const Text('Post'),
            onPressed: () async {
              if (await canPublish(context, 'post for a roommate') && context.mounted) {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const CreatePostScreen()));
              }
            },
          ),
          body: SafeArea(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
                child: Row(children: [
                  const Text('Roommates', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  const Spacer(),
                  IconButton(
                    tooltip: 'My posts', icon: const Icon(Icons.post_add),
                    onPressed: () async {
                      if (await requireAuth(context, 'manage your posts') && context.mounted) {
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const MyPostsScreen()));
                      }
                    },
                  ),
                ]),
              ),
              const TabBar(labelColor: kDark, indicatorColor: kTeal, tabs: [Tab(text: 'Posts'), Tab(text: 'Discover')]),
              const Expanded(child: TabBarView(children: [_PostsFeed(), FlatmateScreen()])),
            ]),
          ),
        ),
      );
}

class _PostsFeed extends StatefulWidget {
  const _PostsFeed();
  @override
  State<_PostsFeed> createState() => _PostsFeedState();
}

class _PostsFeedState extends State<_PostsFeed> {
  String kind = 'all';
  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: Row(children: [
            for (final k in const [['all', 'All'], ['have_room', 'Have a room'], ['need_room', 'Need a room']])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(k[1]), selected: kind == k[0], selectedColor: kMintBg,
                  onSelected: (_) => setState(() => kind = k[0]),
                ),
              ),
          ]),
        ),
        Expanded(
          child: ValueListenableBuilder<String>(
            valueListenable: cityNotifier,
            builder: (_, city, __) => StreamBuilder<List<RoommatePost>>(
              stream: Svc.posts(city),
              builder: (c, s) {
                if (s.hasError) return const EmptyState(Icons.cloud_off, 'Could not load posts.\nCheck your connection.');
                if (!s.hasData) return const Center(child: CircularProgressIndicator(color: kTeal));
                final l = s.data!.where((p) => (kind == 'all' || p.kind == kind) && !Svc.blocked.value.contains(p.ownerId)).toList();
                if (l.isEmpty) return EmptyState(Icons.people_outline, 'No roommate posts in $city yet.\nBe the first — tap Post!');
                return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 90), children: [
                  for (final p in l) _PostCard(p),
                ]);
              },
            ),
          ),
        ),
      ]);
}

class _PostCard extends StatelessWidget {
  final RoommatePost p;
  const _PostCard(this.p);
  @override
  Widget build(BuildContext context) {
    final photo = p.allPhotos.isEmpty ? null : p.allPhotos.first;
    final d = (p.lat == null || p.lng == null || userPos.value == null) ? null : kmBetween(userPos.value!, Pos(p.lat!, p.lng!));
    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RoommatePostScreen(post: p))),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 3))]),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(children: [
            SizedBox(height: 170, width: double.infinity, child: PropertyImage(photo)),
            Positioned(
              top: 10, left: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: p.haveRoom ? kTeal : Colors.deepPurple, borderRadius: BorderRadius.circular(8)),
                child: Text(p.haveRoom ? 'HAS A ROOM' : 'NEEDS A ROOM', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
              ),
            ),
            if (p.allPhotos.length > 1)
              Positioned(right: 10, bottom: 10, child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(10)), child: Text('${p.allPhotos.length} photos', style: const TextStyle(color: Colors.white, fontSize: 11)))),
          ]),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('${p.haveRoom ? 'Rent' : 'Budget'} ₹${p.rent}/month • ${p.locality}${d == null ? '' : ' • ${d.toStringAsFixed(1)} km'}', style: const TextStyle(color: kGrey, fontSize: 12)),
              const SizedBox(height: 8),
              Row(children: [
                Avatar(p.ownerPhoto, p.ownerName, size: 24),
                const SizedBox(width: 8),
                Expanded(child: Text(p.ownerName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
                Text('${p.gender} • ${p.occupation}', style: const TextStyle(fontSize: 11, color: kGrey)),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
