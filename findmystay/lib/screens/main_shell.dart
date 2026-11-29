import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import '../services.dart';
import '../theme.dart';
import 'chats_screen.dart';
import 'explore_screen.dart';
import 'roommate_hub_screen.dart';
import 'home_screen.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';
import 'side_menu.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  final _key = GlobalKey<ScaffoldState>();
  int idx = 0;
  final _subs = <StreamSubscription>[];
  void _go(int i) => setState(() => idx = i);

  @override
  void initState() {
    super.initState();
    // whenever the signed-in user changes: reload blocked list + register for push
    _subs.add(FirebaseAuth.instance.userChanges().listen((u) {
      Svc.watchBlocked();
      if (u != null && !u.isAnonymous) Svc.initMessaging();
    }));
    _subs.add(FirebaseMessaging.onMessage.listen((m) {
      final n = m.notification;
      if (n != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text('${n.title ?? ''}${n.body == null ? '' : ' — ${n.body}'}'),
          action: SnackBarAction(label: 'View', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen()))),
        ));
      }
    }));
    _subs.add(FirebaseMessaging.onMessageOpenedApp.listen((_) {
      if (mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen()));
    }));
  }

  @override
  void dispose() {
    for (final s in _subs) { s.cancel(); }
    super.dispose();
  }

  Widget _chatIcon() => Svc.isGuest
      ? const Icon(Icons.chat_bubble_outline)
      : StreamBuilder(
          stream: Svc.chats(),
          builder: (c, s) {
            final n = (s.data ?? []).where((d) => Svc.isUnread(d.data())).length;
            return Badge(isLabelVisible: n > 0, label: Text('$n'), child: const Icon(Icons.chat_bubble_outline));
          },
        );

  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
        stream: FirebaseAuth.instance.userChanges(),
        builder: (context, s) => Scaffold(
          key: _key,
          drawer: SideMenu(current: idx, onTab: (i) { Navigator.pop(context); _go(i); }),
          body: IndexedStack(key: ValueKey('${s.data?.uid}-${s.data?.isAnonymous}'), index: idx, children: [
            HomeScreen(onMenu: () => _key.currentState?.openDrawer(), onTab: _go),
            const ExploreScreen(),
            const RoommateHubScreen(),
            const ChatsScreen(),
            const ProfileScreen(),
          ]),
          bottomNavigationBar: Container(
            decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 12)]),
            child: BottomNavigationBar(
              currentIndex: idx, onTap: _go, type: BottomNavigationBarType.fixed,
              backgroundColor: Colors.white, elevation: 0, selectedItemColor: kTeal,
              unselectedItemColor: kGrey, selectedFontSize: 11, unselectedFontSize: 11,
              items: [
                const BottomNavigationBarItem(icon: Icon(Icons.home_filled), label: 'Home'),
                const BottomNavigationBarItem(icon: Icon(Icons.search), label: 'Explore'),
                const BottomNavigationBarItem(icon: Icon(Icons.people_outline), label: 'Roommates'),
                BottomNavigationBarItem(icon: _chatIcon(), label: 'Chats'),
                const BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
              ],
            ),
          ),
        ),
      );
}
