import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import '../models.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets.dart';
import 'chat_room_screen.dart';

class RoommatePostScreen extends StatefulWidget {
  final RoommatePost post;
  const RoommatePostScreen({super.key, required this.post});
  @override
  State<RoommatePostScreen> createState() => _RoommatePostScreenState();
}

class _RoommatePostScreenState extends State<RoommatePostScreen> {
  int page = 0;
  RoommatePost get p => widget.post;
  bool get mine => !Svc.isGuest && p.ownerId == Svc.uid;

  Future<void> _chat() async {
    if (!await requireAuth(context, 'message this person') || !mounted) return;
    final id =
        await Svc.openChat(p.ownerId, propertyId: 'p${p.id}', title: p.title);
    if (mounted)
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => ChatRoomScreen(
                  chatId: id, otherUid: p.ownerId, title: p.title)));
  }

  @override
  Widget build(BuildContext context) {
    final photos = p.allPhotos.isEmpty ? <String>[''] : p.allPhotos;
    return Scaffold(
      body: Column(children: [
        Stack(children: [
          SizedBox(
            height: 280,
            child: PageView.builder(
              itemCount: photos.length,
              onPageChanged: (i) => setState(() => page = i),
              itemBuilder: (_, i) =>
                  SizedBox.expand(child: PropertyImage(photos[i])),
            ),
          ),
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 12,
            right: 12,
            child: Row(children: [
              _round(Icons.arrow_back, () => Navigator.pop(context)),
              const Spacer(),
              if (!mine) ...[
                _round(Icons.flag_outlined,
                    () => reportDialog(context, 'post', p.id)),
                const SizedBox(width: 8)
              ],
              _round(
                  Icons.ios_share,
                  () => Share.share(
                      '${p.title} – ₹${p.rent}/month in ${p.locality}. See it on FindMyStay: $kPlayUrl')),
            ]),
          ),
          Positioned(
            right: 14,
            bottom: 26,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(14)),
              child: Text(
                  page < p.roomPhotos.length
                      ? 'Room ${page + 1}/${p.roomPhotos.length}'
                      : 'Me ${page - p.roomPhotos.length + 1}/${p.selfPhotos.length}',
                  style: const TextStyle(color: Colors.white, fontSize: 12)),
            ),
          ),
        ]),
        Expanded(
          child: Transform.translate(
            offset: const Offset(0, -18),
            child: Container(
              decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(24))),
              child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                  children: [
                    Container(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                            color:
                                p.haveRoom ? kMintBg : const Color(0xFFEDE7FB),
                            borderRadius: BorderRadius.circular(8)),
                        child: Text(
                            p.haveRoom
                                ? 'Has a room, needs a roommate'
                                : 'Looking for a room / roommate',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: p.haveRoom ? kDark : Colors.deepPurple)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(p.title,
                        style: const TextStyle(
                            fontSize: 22, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text(
                        '${p.haveRoom ? 'Rent' : 'Budget'} ₹${NumberFormat.decimalPattern('en_IN').format(p.rent)}/month',
                        style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: kDark)),
                    const SizedBox(height: 6),
                    Row(children: [
                      const Icon(Icons.location_on, size: 15, color: kTeal),
                      Expanded(
                          child: Text(
                              ' ${p.address.isEmpty ? p.locality : '${p.address}, ${p.locality}'}, ${p.city}',
                              style:
                                  const TextStyle(fontSize: 12, color: kGrey))),
                    ]),
                    const SizedBox(height: 14),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      _chip(Icons.wc, 'Prefers: ${p.gender}'),
                      _chip(Icons.work_outline, p.occupation),
                      if (p.moveIn != null)
                        _chip(Icons.calendar_today_outlined,
                            'Move-in ${DateFormat('d MMM').format(p.moveIn!)}'),
                    ]),
                    const SizedBox(height: 18),
                    Text(p.haveRoom ? 'About the room & home' : 'About me',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text(
                        p.description.isEmpty
                            ? 'No description provided.'
                            : p.description,
                        style: const TextStyle(color: kGrey, height: 1.4)),
                    if (p.roomPhotos.isNotEmpty && p.selfPhotos.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      const Text('Photos',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 90,
                        child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              for (final u in p.allPhotos)
                                Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: SizedBox(
                                            width: 90,
                                            child: PropertyImage(u)))),
                            ]),
                      ),
                    ],
                    const SizedBox(height: 18),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Avatar(p.ownerPhoto, p.ownerName, size: 46),
                      title: Text(p.ownerName,
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: p.createdAt == null
                          ? null
                          : Text(
                              'Posted ${DateFormat('d MMM yyyy').format(p.createdAt!)}'),
                    ),
                  ]),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
            child: mine
                ? Row(children: [
                    Expanded(
                        child: OutlinedButton(
                            onPressed: () async {
                              await Svc.setPostActive(p.id, !p.active);
                              if (context.mounted) {
                                toast(context,
                                    p.active ? 'Post hidden' : 'Post live');
                                Navigator.pop(context);
                              }
                            },
                            child: Text(p.active ? 'Hide post' : 'Show post'))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: OutlinedButton(
                            onPressed: () async {
                              if (await confirmDialog(context, 'Delete post?',
                                  'This cannot be undone.', 'Delete')) {
                                await Svc.deletePost(p.id);
                                if (context.mounted) Navigator.pop(context);
                              }
                            },
                            child: const Text('Delete',
                                style: TextStyle(color: Colors.red)))),
                  ])
                : PrimaryButton('Message ${p.ownerName.split(' ').first}',
                    arrow: false, onTap: _chat),
          ),
        ),
      ]),
    );
  }

  Widget _round(IconData i, VoidCallback t) => GestureDetector(
        onTap: t,
        child: Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
                color: Colors.white, shape: BoxShape.circle),
            child: Icon(i, color: kInk, size: 19)),
      );
  Widget _chip(IconData i, String l) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
            color: kField, borderRadius: BorderRadius.circular(10)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(i, size: 14, color: kDark),
          const SizedBox(width: 4),
          Text(l,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600))
        ]),
      );
}
