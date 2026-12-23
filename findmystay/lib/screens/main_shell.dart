import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import '../services.dart';
import '../theme.dart';
import 'chats_screen.dart';
import 'flatmate_screen.dart';
import 'home_screen.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';
import 'roommate_hub_screen.dart';
import 'side_menu.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int idx = 0;
  final _scaffold = GlobalKey<ScaffoldState>();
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
          content:
              Text('${n.title ?? ''}${n.body == null ? '' : ' — ${n.body}'}'),
          action: SnackBarAction(
              label: 'View',
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const NotificationsScreen()))),
        ));
      }
    }));
    _subs.add(FirebaseMessaging.onMessageOpenedApp.listen((_) {
      if (mounted) {
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const NotificationsScreen()));
      }
    }));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  Widget _chatIcon() => Svc.isGuest
      ? const Icon(Icons.chat_bubble_outline)
      : StreamBuilder(
          stream: Svc.chats(),
          builder: (c, s) {
            final n =
                (s.data ?? []).where((d) => Svc.isUnread(d.data())).length;
            return Badge(
                isLabelVisible: n > 0,
                label: Text('$n'),
                child: const Icon(Icons.chat_bubble_outline));
          },
        );

  Widget _navItem(int index, IconData icon, String label, {Widget? child}) {
    final selected = idx == index;
    final color = selected ? kTeal : kGrey;
    return Expanded(
      child: InkWell(
        onTap: () => _go(index),
        child: SizedBox(
          height: 68,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              child ?? Icon(icon, color: color, size: 23),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  color: color,
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _discoverNavButton() => Expanded(
        child: InkWell(
          onTap: () => _go(2),
          borderRadius: BorderRadius.circular(32),
          child: SizedBox(
            height: 68,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2457EB),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF2457EB).withValues(alpha: 0.22),
                        blurRadius: 9,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.auto_awesome,
                      color: Colors.white, size: 28),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Discover',
                  style: TextStyle(
                    color: kDark,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => PopScope(
        // Android back: close the menu, then return to Home, then exit
        canPop: idx == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (_scaffold.currentState?.isDrawerOpen ?? false) {
            _scaffold.currentState!.closeDrawer();
          } else {
            _go(0);
          }
        },
        child: Scaffold(
        key: _scaffold,
        drawer: SideMenu(
            current: idx,
            onTab: (i) {
              Navigator.pop(context);
              _go(i);
            }),
        body: Builder(
          builder: (scaffoldContext) => IndexedStack(
            index: idx,
            children: [
              HomeScreen(
                onMenu: () => Scaffold.of(scaffoldContext).openDrawer(),
                onTab: _go,
              ),
              const RoommateHubScreen(),
              const FlatmateScreen(),
              const ChatsScreen(),
              const ProfileScreen(),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(10, 0, 10, 8),
          child: Container(
            height: 74,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x1A000000),
                    blurRadius: 16,
                    offset: Offset(0, 4)),
              ],
            ),
            child: Row(
              children: [
                _navItem(0, Icons.home_filled, 'Home'),
                _navItem(1, Icons.apartment_outlined, 'Find Flat'),
                _discoverNavButton(),
                _navItem(
                  3,
                  Icons.chat_bubble_outline,
                  'Chats',
                  child: IconTheme(
                    data: IconThemeData(
                        color: idx == 3 ? kTeal : kGrey, size: 23),
                    child: _chatIcon(),
                  ),
                ),
                _navItem(4, Icons.person, 'Profile'),
              ],
            ),
          ),
        ),
      ));
}
