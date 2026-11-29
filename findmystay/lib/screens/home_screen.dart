import 'package:flutter/material.dart';
import '../models.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets.dart';
import 'explore_screen.dart';
import 'property_details_screen.dart';
import '../location.dart';
import 'notifications_screen.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback onMenu;
  final ValueChanged<int> onTab;
  const HomeScreen({super.key, required this.onMenu, required this.onTab});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final search = TextEditingController();

  void _r() { if (mounted) setState(() {}); }

  @override
  void initState() {
    super.initState();
    userPos.addListener(_r);
    WidgetsBinding.instance.addPostFrameCallback((_) => _initLocation());
  }

  @override
  void dispose() { userPos.removeListener(_r); super.dispose(); }

  Future<void> _initLocation() async {
    final perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.whileInUse || perm == LocationPermission.always) { await locate(); return; }
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('asked_loc') == true || !mounted) return;
    await prefs.setBool('asked_loc', true);
    if (!mounted) return;
    final ok = await confirmDialog(context, 'Find stays near you', 'Allow location access so we can show the closest PGs, hostels and flats and how far they are.', 'Allow');
    if (ok && mounted) useMyLocation(context);
  }

  void _explore({String type = 'Any', String query = ''}) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => ExploreScreen(standalone: true, type: type, query: query)));

  @override
  Widget build(BuildContext context) => SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 16), children: [
          Row(children: [
            IconButton(onPressed: widget.onMenu, icon: const Icon(Icons.menu), padding: EdgeInsets.zero, constraints: const BoxConstraints()),
            const SizedBox(width: 10),
            const Icon(Icons.location_on, color: kTeal, size: 22),
            PopupMenuButton<String>(
              onSelected: (c) => cityNotifier.value = c,
              itemBuilder: (_) => [for (final c in kCities) PopupMenuItem(value: c, child: Text(c))],
              child: ValueListenableBuilder<String>(
                valueListenable: cityNotifier,
                builder: (_, c, __) => Row(children: [
                  Text(' $c', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const Icon(Icons.keyboard_arrow_down),
                ]),
              ),
            ),
            const Spacer(),
            IconButton(icon: Icon(userPos.value == null ? Icons.location_searching : Icons.my_location, color: kTeal), onPressed: () => useMyLocation(context)),
            StreamBuilder<int>(
              stream: Svc.isGuest ? null : Svc.unreadNotifications(),
              builder: (c, s) => Badge(
                isLabelVisible: (s.data ?? 0) > 0,
                label: Text('${s.data ?? 0}'),
                child: IconButton(
                  icon: const Icon(Icons.notifications_none, size: 26),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen())),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 14),
          TextField(
            controller: search,
            textInputAction: TextInputAction.search,
            onSubmitted: (q) => _explore(query: q),
            decoration: InputDecoration(
              hintText: 'Search locality, college or office...', hintStyle: const TextStyle(color: kGrey, fontSize: 14),
              prefixIcon: const Icon(Icons.search, color: kGrey), filled: true, fillColor: kField,
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 16),
          Row(children: [
            _cat(Icons.home, 'PG Stays', kTeal, kMintBg, () => _explore(type: 'PG')),
            _cat(Icons.bed, 'Hostel', Colors.orange, const Color(0xFFFFF0E0), () => _explore(type: 'Hostel')),
            _cat(Icons.apartment, 'Flats', Colors.green, const Color(0xFFE5F6EA), () => _explore(type: 'Flat')),
            _cat(Icons.people_alt, 'Flatmates', Colors.deepPurple, const Color(0xFFEDE7FB), () => widget.onTab(2)),
          ]),
          const SizedBox(height: 16),
          Container(
            height: 98,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(colors: [Color(0xFF0B4E6A), Color(0xFF0E7C86)])),
            child: Row(children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    ValueListenableBuilder<String>(
                      valueListenable: cityNotifier,
                      builder: (_, c, __) => Text('Premium PGs\nin $c',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16, height: 1.2)),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => _explore(type: 'PG'),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                        child: const Text('Explore  →', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: kDark)),
                      ),
                    ),
                  ]),
                ),
              ),
              Image.asset('assets/images/home_banner.png', width: 125, height: 98, fit: BoxFit.cover),
            ]),
          ),
          const SizedBox(height: 18),
          GestureDetector(onTap: () => _explore(), child: sectionTitle(userPos.value == null ? 'Recommended for you' : 'Nearest to you', action: 'See all →')),
          const SizedBox(height: 10),
          ValueListenableBuilder<String>(
            valueListenable: cityNotifier,
            builder: (_, city, __) => StreamBuilder<List<Property>>(
              stream: Svc.properties(city, limit: 30),
              builder: (c, s) {
                if (s.hasError) return const Padding(padding: EdgeInsets.all(20), child: Text('Could not load listings. Check your connection.'));
                if (!s.hasData) return const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: kTeal)));
                final l = sortProps(s.data!, 'Nearest', userPos.value).take(5).toList();
                if (l.isEmpty) {
                  return SizedBox(
                    height: 220,
                    child: EmptyState(Icons.home_work_outlined, 'No listings in $city yet.\nBe the first to list a property!',
                        action: 'List a property', onAction: () => openListProperty(context)),
                  );
                }
                return Column(children: [
                  for (final p in l)
                    PropertyCard(p, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PropertyDetailsScreen(id: p.id)))),
                ]);
              },
            ),
          ),
          const SizedBox(height: 6),
          GestureDetector(onTap: () => widget.onTab(2), child: sectionTitle('Find a Flatmate', action: 'See all →')),
          const SizedBox(height: 10),
          FutureBuilder<List<AppUser>>(
            future: Svc.isGuest ? Future.value(<AppUser>[]) : Svc.candidates(),
            builder: (c, s) {
              final u = (s.data ?? []).isEmpty ? null : s.data!.first;
              if (u == null) {
                return GestureDetector(
                  onTap: () => widget.onTab(2),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: kMintBg, borderRadius: BorderRadius.circular(14)),
                    child: const Row(children: [
                      Icon(Icons.people_outline, color: kDark),
                      SizedBox(width: 10),
                      Expanded(child: Text('Find compatible flatmates near you', style: TextStyle(fontWeight: FontWeight.w600))),
                      Icon(Icons.chevron_right),
                    ]),
                  ),
                );
              }
              return GestureDetector(
                onTap: () => widget.onTab(2),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: kMintBg, borderRadius: BorderRadius.circular(14)),
                  child: Row(children: [
                    Avatar(u.photoUrl, u.name),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${u.name}${u.age > 0 ? ', ${u.age}' : ''} • ${u.occupation.isEmpty ? 'Looking for a flatmate' : u.occupation}',
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                        if (u.area.isNotEmpty) Text('Prefers ${u.area}', style: const TextStyle(fontSize: 11, color: kGrey)),
                      ]),
                    ),
                  ]),
                ),
              );
            },
          ),
        ]),
      );

  Widget _cat(IconData i, String l, Color c, Color bg, VoidCallback t) => Expanded(
        child: GestureDetector(
          onTap: t,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              Icon(i, color: c, size: 26),
              const SizedBox(height: 6),
              Text(l, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );
}
