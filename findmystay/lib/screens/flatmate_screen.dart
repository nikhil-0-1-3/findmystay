import 'package:flutter/material.dart';
import '../models.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets.dart';
import 'chat_room_screen.dart';
import 'create_post_screen.dart';
import 'edit_profile_screen.dart';

class FlatmateScreen extends StatefulWidget {
  const FlatmateScreen({super.key});
  @override
  State<FlatmateScreen> createState() => _FlatmateScreenState();
}

class _FlatmateScreenState extends State<FlatmateScreen>
    with SingleTickerProviderStateMixin {
  List<AppUser>? people;
  AppUser? meUser;
  bool busy = false;
  late final AnimationController _swipeController;
  late Animation<Offset> _swipeAnimation;
  Offset _dragOffset = Offset.zero;
  bool _isAnimating = false;

  @override
  void initState() {
    super.initState();
    _swipeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    _swipeAnimation =
        Tween<Offset>(begin: Offset.zero, end: Offset.zero).animate(
      CurvedAnimation(parent: _swipeController, curve: Curves.easeOutCubic),
    );
    _swipeController.addListener(() {
      if (_isAnimating && mounted) setState(() {});
    });
    cityNotifier.addListener(_cityChanged);
    if (!Svc.isGuest) _load();
  }

  void _cityChanged() {
    if (Svc.isGuest || !mounted) return;
    setState(() => people = null);
    _load();
  }

  @override
  void dispose() {
    cityNotifier.removeListener(_cityChanged);
    _swipeController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final city = cityNotifier.value;
    try {
      final r = await Future.wait([Svc.candidates(), Svc.getUser(Svc.uid)]);
      if (city != cityNotifier.value) return; // a newer load is running
      if (mounted) setState(() { people = r[0] as List<AppUser>; meUser = r[1] as AppUser?; });
    } catch (_) {
      if (mounted && city == cityNotifier.value) setState(() => people = []);
    }
  }

  Future<void> _swipe(String type) async {
    if (busy || people == null) return;
    if (people!.isEmpty) return toast(context, 'No profiles to swipe right now.');
    busy = true;
    final u = people!.first;
    final size = MediaQuery.sizeOf(context);
    final destination = switch (type) {
      'pass' => Offset(-size.width * 1.25, _dragOffset.dy),
      'super' => Offset(_dragOffset.dx, -size.height * 1.1),
      _ => Offset(size.width * 1.25, _dragOffset.dy),
    };
    try {
      await _animateSwipe(destination);
      final matched = await Svc.swipe(u.uid, type);
      if (!mounted) return;
      setState(() {
        people?.removeWhere((x) => x.uid == u.uid);
        _dragOffset = Offset.zero;
        _isAnimating = false;
      });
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
      if (mounted) {
        await _animateSwipe(Offset.zero);
        if (mounted) toast(context, 'Something went wrong. Try again.');
      }
    } finally {
      busy = false;
    }
  }

  Future<void> _animateSwipe(Offset destination) async {
    _swipeAnimation = Tween<Offset>(
      begin: _isAnimating ? _swipeAnimation.value : _dragOffset,
      end: destination,
    ).animate(CurvedAnimation(
      parent: _swipeController,
      curve: Curves.easeOutCubic,
    ));
    _isAnimating = true;
    _swipeController.reset();
    try {
      await _swipeController.forward();
    } on TickerCanceled {
      return;
    }
    if (!mounted) return;
    _dragOffset = destination;
    _isAnimating = false;
  }

  void _startDrag() {
    if (busy) return;
    if (_isAnimating) {
      _dragOffset = _swipeAnimation.value;
      _swipeController.stop();
      _isAnimating = false;
    }
  }

  void _updateDrag(DragUpdateDetails details) {
    if (busy) return;
    setState(() => _dragOffset += details.delta);
  }

  void _endDrag(DragEndDetails details) {
    if (busy) return;
    final threshold = MediaQuery.sizeOf(context).width * 0.24;
    if (_dragOffset.dx.abs() >= threshold) {
      _swipe(_dragOffset.dx > 0 ? 'like' : 'pass');
    } else {
      _animateSwipe(Offset.zero);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (Svc.isGuest) return const SafeArea(child: GuestPrompt('Sign in to find compatible flatmates.'));
    final u = (people == null || people!.isEmpty) ? null : people!.first;
    final swipeOffset = _isAnimating ? _swipeAnimation.value : _dragOffset;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
        child: Column(children: [
          Row(children: [
            const Expanded(
              child: Text('Find Your Flatmate', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ),
            FilledButton.icon(
              onPressed: () async {
                if (await canPublish(context, 'post for a roommate') && context.mounted) {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const CreatePostScreen()));
                }
              },
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Post'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF2457EB),
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
            ),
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
                    ? EmptyState(Icons.people_outline, "You're all caught up in ${cityNotifier.value}!\nCheck back soon for new people.", action: 'Refresh', onAction: () {
                        setState(() => people = null); // show the spinner so the tap is visible
                        _load();
                      })
                    : GestureDetector(
                        onPanStart: (_) => _startDrag(),
                        onPanUpdate: _updateDrag,
                        onPanEnd: _endDrag,
                        child: Transform.translate(
                          offset: swipeOffset,
                          child: Transform.rotate(
                            angle: swipeOffset.dx /
                                MediaQuery.sizeOf(context).width *
                                0.18,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                _card(u),
                                if (swipeOffset.dx.abs() > 18)
                                  Positioned(
                                    top: 28,
                                    left: swipeOffset.dx < 0 ? 20 : null,
                                    right: swipeOffset.dx > 0 ? 20 : null,
                                    child: _swipeStamp(
                                      swipeOffset.dx > 0 ? 'LIKE' : 'NOPE',
                                      swipeOffset.dx > 0
                                          ? Colors.green
                                          : Colors.red,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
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
  Widget _swipeStamp(String label, Color color) => Transform.rotate(
        angle: label == 'LIKE' ? -0.15 : 0.15,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            border: Border.all(color: color, width: 3),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 24,
              fontWeight: FontWeight.w900,
              letterSpacing: 2,
            ),
          ),
        ),
      );

  Widget _action(IconData i, Color c, double s, VoidCallback t) => GestureDetector(
        onTap: t,
        child: Container(
          width: s, height: s,
          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x22000000), blurRadius: 10, offset: Offset(0, 3))]),
          child: Icon(i, color: c, size: s * 0.45),
        ),
      );
}
