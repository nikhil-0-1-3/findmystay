import 'package:flutter/material.dart';
import '../models.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets.dart';
import 'chat_room_screen.dart';
import 'edit_profile_screen.dart';

class FlatmateScreen extends StatefulWidget {
  const FlatmateScreen({super.key});
  @override
  State<FlatmateScreen> createState() => _FlatmateScreenState();
}

class _FlatmateScreenState extends State<FlatmateScreen> {
  List<AppUser>? people;
  AppUser? meUser;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    if (!Svc.isGuest) _load();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([Svc.candidates(), Svc.getUser(Svc.uid)]);
      if (mounted) setState(() { people = r[0] as List<AppUser>; meUser = r[1] as AppUser?; });
    } catch (_) {
      if (mounted) setState(() => people = []);
    }
  }

  Future<void> _swipe(String type) async {
    if (busy || people == null || people!.isEmpty) return;
    busy = true;
    final u = people!.first;
    try {
      final matched = await Svc.swipe(u.uid, type);
      setState(() => people!.removeAt(0));
      if (matched && mounted) {
        final chat = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text("It's a match! 🎉"),
            content: Text('You and ${u.name} liked each other. Say hello!'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Later')),
              TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Chat')),
            ],
          ),
        );
        if (chat == true && mounted) {
          final id = await Svc.openChat(u.uid);
          if (mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => ChatRoomScreen(chatId: id, otherUid: u.uid)));
        }
      }
    } catch (_) {
      if (mounted) toast(context, 'Something went wrong. Try again.');
    }
    busy = false;
  }

  @override
  Widget build(BuildContext context) {
    if (Svc.isGuest) return const SafeArea(child: GuestPrompt('Sign in to find compatible flatmates.'));
    final u = (people == null || people!.isEmpty) ? null : people!.first;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
        child: Column(children: [
          const Row(children: [
            Text('Find Your Flatmate', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ]),
          if (meUser != null && !meUser!.lookingForFlatmate)
            GestureDetector(
              onTap: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const EditProfileScreen()));
                _load();
              },
              child: Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: kMintBg, borderRadius: BorderRadius.circular(12)),
                child: const Row(children: [
                  Icon(Icons.info_outline, color: kDark, size: 18),
                  SizedBox(width: 8),
                  Expanded(child: Text('Turn on "Looking for a flatmate" in your profile so others can find you.', style: TextStyle(fontSize: 12))),
                ]),
              ),
            ),
          const SizedBox(height: 12),
          Expanded(
            child: people == null
                ? const Center(child: CircularProgressIndicator(color: kTeal))
                : u == null
                    ? EmptyState(Icons.people_outline, "You're all caught up in ${cityNotifier.value}!\nCheck back soon for new people.", action: 'Refresh', onAction: _load)
                    : _card(u),
          ),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _action(Icons.close, kInk, 56, () => _swipe('pass')),
            _action(Icons.favorite, Colors.red, 62, () => _swipe('like')),
            _action(Icons.star, Colors.amber, 56, () => _swipe('super')),
          ]),
        ]),
      ),
    );
  }

  Widget _card(AppUser u) {
    final score = meUser == null ? 0 : u.matchWith(meUser!);
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Stack(fit: StackFit.expand, children: [
            u.photoUrl.isEmpty
                ? Container(color: kMintBg, alignment: Alignment.center, child: Text(u.name.isEmpty ? '?' : u.name[0], style: const TextStyle(fontSize: 90, color: kDark, fontWeight: FontWeight.w800)))
                : PropertyImage(u.photoUrl),
            Positioned(top: 12, left: 12, child: GestureDetector(onTap: () => reportDialog(context, 'user', u.uid), child: const CircleAvatar(radius: 16, backgroundColor: Colors.white70, child: Icon(Icons.flag_outlined, size: 18, color: kInk)))),
            if (score > 0)
              Positioned(
                top: 12, right: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: kMint, borderRadius: BorderRadius.circular(10)),
                  child: Text('$score% Match', style: const TextStyle(color: kDark, fontWeight: FontWeight.w800, fontSize: 12)),
                ),
              ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text('${u.name}${u.age > 0 ? ', ${u.age}' : ''} ', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              if (u.verified) const Icon(Icons.verified, color: Colors.blue, size: 18),
            ]),
            if (u.occupation.isNotEmpty) Text(u.occupation, style: const TextStyle(color: kGrey, fontSize: 12)),
            const SizedBox(height: 8),
            if (u.budgetMax > 0) _info(Icons.account_balance_wallet_outlined, '₹${(u.budgetMin / 1000).round()}k-${(u.budgetMax / 1000).round()}k'),
            if (u.area.isNotEmpty) _info(Icons.location_on_outlined, 'Prefer: ${u.area}'),
            if (u.moveIn.isNotEmpty) _info(Icons.calendar_today_outlined, 'Move-in: ${u.moveIn}'),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [for (final t in u.interests.take(4)) Chip(label: Text(t, style: const TextStyle(fontSize: 11, color: kDark)), backgroundColor: kMintBg, side: BorderSide.none, visualDensity: VisualDensity.compact)]),
          ]),
        ),
      ]),
    );
  }

  Widget _info(IconData i, String t) => Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(children: [Icon(i, size: 16, color: kGrey), const SizedBox(width: 8), Text(t, style: const TextStyle(fontSize: 13))]));
  Widget _action(IconData i, Color c, double s, VoidCallback t) => GestureDetector(
        onTap: t,
        child: Container(
          width: s, height: s,
          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x22000000), blurRadius: 10, offset: Offset(0, 3))]),
          child: Icon(i, color: c, size: s * 0.45),
        ),
      );
}
