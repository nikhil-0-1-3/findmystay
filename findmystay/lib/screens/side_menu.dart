import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets.dart';
import 'my_listings_screen.dart';
import 'notifications_screen.dart';
import 'settings_screen.dart';

class SideMenu extends StatelessWidget {
  final int current;
  final ValueChanged<int> onTab;
  const SideMenu({super.key, required this.current, required this.onTab});

  @override
  Widget build(BuildContext context) {
    void push(Widget w) {
      Navigator.pop(context);
      Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    }

    final items = <List<dynamic>>[
      [Icons.home_filled, 'Home', () => onTab(0), 0],
      [Icons.apartment_outlined, 'Find Flat', () => onTab(1), 1],
      [Icons.auto_awesome, 'Discover', () => onTab(2), 2],
      [Icons.chat_bubble_outline, 'My Chats', () => onTab(3), 3],
      [
        Icons.notifications_none,
        'Notifications',
        () => push(const NotificationsScreen()),
        -1
      ],
      [
        Icons.apartment,
        'My Listings',
        () async {
          Navigator.pop(context);
          if (await requireAuth(context, 'manage your listings') &&
              context.mounted) {
            Navigator.push(context,
                MaterialPageRoute(builder: (_) => const MyListingsScreen()));
          }
        },
        -1
      ],
      [
        Icons.settings_outlined,
        'Settings',
        () => push(const SettingsScreen()),
        -1
      ],
      [
        Icons.help_outline,
        'Help & Support',
        () =>
            openUrl(context, 'mailto:$kSupportEmail?subject=Nesta%20support'),
        -1
      ],
      [
        Icons.info_outline,
        'About Us',
        () => showAboutDialog(
            context: context,
            applicationName: 'Nesta',
            applicationVersion: '1.0.0'),
        -1
      ],
    ];
    return Drawer(
      width: MediaQuery.of(context).size.width * .72,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(),
      child: Column(children: [
        Container(
          width: double.infinity,
          color: kDark,
          padding: EdgeInsets.fromLTRB(
              20, MediaQuery.of(context).padding.top + 20, 20, 20),
          child: const Row(children: [
            Logo(size: 34),
            SizedBox(width: 6),
            Text('Nesta',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800))
          ]),
        ),
        Expanded(
          child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                for (final it in items)
                  ListTile(
                    selected: it[3] == current,
                    selectedColor: kTeal,
                    leading: Icon(it[0] as IconData,
                        color: it[3] == current ? kTeal : kDark),
                    title: Text(it[1] as String,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    onTap: it[2] as VoidCallback,
                  ),
                GestureDetector(
                  onTap: () {
                    final code = Svc.me == null
                        ? ''
                        : Svc.uid.substring(0, 6).toUpperCase();
                    Share.share(
                        'Find PGs, flats and flatmates on Nesta! Use my code $code. $kPlayUrl');
                  },
                  child: Container(
                    margin: const EdgeInsets.all(16),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                        color: kMint, borderRadius: BorderRadius.circular(14)),
                    child: const Row(children: [
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text('Refer a Friend',
                                style: TextStyle(
                                    fontWeight: FontWeight.w800, color: kDark)),
                            Text('Invite friends to Nesta',
                                style: TextStyle(fontSize: 12, color: kDark))
                          ])),
                      Icon(Icons.card_giftcard, color: Colors.orange, size: 32),
                    ]),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.logout, color: Colors.red),
                  title: const Text('Log Out',
                      style: TextStyle(
                          color: Colors.red, fontWeight: FontWeight.w600)),
                  onTap: () => logout(context),
                ),
              ]),
        ),
      ]),
    );
  }
}
