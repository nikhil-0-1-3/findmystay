import 'package:flutter/material.dart';
import '../models.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets.dart';
import 'chats_screen.dart';
import 'edit_profile_screen.dart';
import 'matches_screen.dart';
import 'my_posts_screen.dart';
import 'notifications_screen.dart';
import 'my_listings_screen.dart';
import 'saved_screen.dart';
import 'settings_screen.dart';
import 'visits_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context) {
    if (Svc.isGuest) {
      return SafeArea(
        child: ListView(children: [
          const SizedBox(height: 60),
          const GuestPrompt(
              'Sign in to manage your profile, saved homes and listings.'),
          const SizedBox(height: 120),
          ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Settings'),
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()))),
        ]),
      );
    }
    void go(Widget w) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    final items = <List<dynamic>>[
      [
        Icons.notifications_none,
        'Notifications',
        () => go(const NotificationsScreen())
      ],
      [
        Icons.edit_outlined,
        'Edit Profile',
        () => go(const EditProfileScreen())
      ],
      [
        Icons.chat_bubble_outline,
        'My Enquiries',
        () => go(Scaffold(appBar: AppBar(), body: const ChatsScreen()))
      ],
      [Icons.post_add, 'My Roommate Posts', () => go(const MyPostsScreen())],
      [
        Icons.favorite_border,
        'Saved Properties',
        () => go(const SavedScreen())
      ],
      [Icons.people_outline, 'My Flatmates', () => go(const MatchesScreen())],
      [Icons.apartment, 'My Listings', () => go(const MyListingsScreen())],
      [Icons.history, 'Visit History', () => go(const VisitsScreen())],
      [Icons.settings_outlined, 'Settings', () => go(const SettingsScreen())],
      [
        Icons.help_outline,
        'Help & Support',
        () =>
            openUrl(context, 'mailto:$kSupportEmail?subject=Nesta%20support')
      ],
    ];
    return SafeArea(
      child: StreamBuilder<AppUser?>(
        stream: Svc.userStream(Svc.uid),
        builder: (c, s) {
          final u = s.data;
          return ListView(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 16),
              children: [
                Center(
                    child: Avatar(
                        u?.photoUrl ?? '', u?.name ?? Svc.me?.displayName ?? '',
                        size: 96)),
                const SizedBox(height: 10),
                Center(
                    child: Text(u?.name ?? Svc.me?.displayName ?? '',
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w800))),
                Center(
                    child: Text(Svc.me?.email ?? Svc.me?.phoneNumber ?? '',
                        style: const TextStyle(color: kGrey, fontSize: 12))),
                if (u?.verified == true) ...[
                  const SizedBox(height: 8),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                          color: kMintBg,
                          borderRadius: BorderRadius.circular(14)),
                      child:
                          const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.verified, color: kTeal, size: 14),
                        SizedBox(width: 4),
                        Text('Verified User',
                            style: TextStyle(
                                color: kDark,
                                fontSize: 12,
                                fontWeight: FontWeight.w700))
                      ]),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                if (!Svc.emailVerified && Svc.me?.email != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                        color: const Color(0xFFFFF4E0),
                        borderRadius: BorderRadius.circular(12)),
                    child: Row(children: [
                      const Icon(Icons.mark_email_unread_outlined,
                          color: Colors.orange),
                      const SizedBox(width: 8),
                      const Expanded(
                          child: Text('Verify your email to list properties',
                              style: TextStyle(fontSize: 12))),
                      TextButton(
                          onPressed: () async {
                            await Svc.resendVerification();
                            if (context.mounted)
                              toast(context, 'Verification link sent');
                          },
                          child: const Text('Resend')),
                      TextButton(
                          onPressed: () async {
                            final ok = await Svc.reloadUser();
                            if (context.mounted)
                              toast(context,
                                  ok ? 'Email verified!' : 'Not verified yet');
                          },
                          child: const Text('Done')),
                    ]),
                  ),
                for (final it in items)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: Icon(it[0] as IconData, color: kDark),
                    title: Text(it[1] as String,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    trailing: const Icon(Icons.chevron_right, color: kGrey),
                    onTap: it[2] as VoidCallback,
                  ),
              ]);
        },
      ),
    );
  }
}
