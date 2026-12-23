import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../location.dart';
import '../models.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets.dart';
import 'explore_screen.dart';
import 'notifications_screen.dart';
import 'property_details_screen.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback onMenu;
  final ValueChanged<int> onTab;
  const HomeScreen({super.key, required this.onMenu, required this.onTab});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final search = TextEditingController();

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    userPos.addListener(_refresh);
    cityNotifier.addListener(_refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) => _initLocation());
  }

  @override
  void dispose() {
    userPos.removeListener(_refresh);
    cityNotifier.removeListener(_refresh);
    search.dispose();
    super.dispose();
  }

  Future<void> _initLocation() async {
    final permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always) {
      await locate();
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('asked_loc') == true || !mounted) return;
    await prefs.setBool('asked_loc', true);
    if (!mounted) return;
    final allowed = await confirmDialog(
      context,
      'Find stays near you',
      'Allow location access so we can show the closest PGs, hostels and flats.',
      'Allow',
    );
    if (allowed && mounted) useMyLocation(context);
  }

  void _explore({String type = 'Any', String query = ''}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ExploreScreen(
          standalone: true,
          type: type,
          query: query,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 20),
          children: [
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFDDEEFF), Color(0xFFF8FBFF)],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: widget.onMenu,
                          icon: const Icon(Icons.menu_rounded,
                              color: kDark, size: 28),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                        const SizedBox(width: 12),
                        const Icon(Icons.location_on,
                            color: Color(0xFF0A66FF), size: 24),
                        Flexible(
                          child: PopupMenuButton<String>(
                            onSelected: (city) => city == 'gps'
                                ? useMyLocation(context)
                                : chooseCity(city),
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                value: 'gps',
                                child: Text('Use my current location'),
                              ),
                              for (final city in kCities)
                                PopupMenuItem(
                                  value: city,
                                  child: Text(city),
                                ),
                            ],
                            child: ValueListenableBuilder<String>(
                              valueListenable: cityNotifier,
                              builder: (_, city, __) => Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      ' $city',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: kDark,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                  const Icon(Icons.keyboard_arrow_down,
                                      color: kDark),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const Spacer(),
                        StreamBuilder<int>(
                          stream:
                              Svc.isGuest ? null : Svc.unreadNotifications(),
                          builder: (_, snapshot) => Badge(
                            isLabelVisible: (snapshot.data ?? 0) > 0,
                            label: Text('${snapshot.data ?? 0}'),
                            child: IconButton(
                              icon: const Icon(Icons.notifications_none,
                                  color: kDark, size: 27),
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const NotificationsScreen(),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          tooltip: 'Profile',
                          onPressed: () => widget.onTab(4),
                          icon: const Icon(Icons.account_circle,
                              color: kDark, size: 34),
                        ),
                      ],
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(44, 2, 0, 0),
                        child: Text(
                          'Find your perfect stay & flatmate',
                          style: TextStyle(
                            color: kDark.withValues(alpha: 0.78),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      height: 58,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x1A1B4ED1),
                            blurRadius: 12,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: TextField(
                        controller: search,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (query) => _explore(query: query),
                        decoration: InputDecoration(
                          hintText: 'Search PG, Hostel, Flats or Flatmates...',
                          hintStyle: const TextStyle(
                            color: Color(0xFF5E6685),
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                          prefixIcon: const Icon(
                            Icons.search,
                            color: kDark,
                            size: 28,
                          ),
                          suffixIcon: IconButton(
                            onPressed: () => widget.onTab(1),
                            icon: const Icon(
                              Icons.tune_rounded,
                              color: kDark,
                              size: 25,
                            ),
                          ),
                          border: InputBorder.none,
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 17),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  _categoryCard(
                    Icons.home_rounded,
                    'PG',
                    'Stay Comfortably',
                    const Color(0xFF1682F8),
                    () => _explore(type: 'PG'),
                  ),
                  _categoryCard(
                    Icons.apartment_rounded,
                    'Hostel',
                    'Affordable Stay',
                    const Color(0xFF2459B7),
                    () => _explore(type: 'Hostel'),
                  ),
                  _categoryCard(
                    Icons.business_rounded,
                    'Flats',
                    'Find Your Home',
                    const Color(0xFF167DC1),
                    () => _explore(type: 'Flat'),
                  ),
                  _categoryCard(
                    Icons.people_alt_rounded,
                    'Find Flatmates',
                    'Share & Save',
                    const Color(0xFF4B68DF),
                    () => widget.onTab(2),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _heroBanner(),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
              child: Row(
                children: [
                  const Text(
                    '🔥',
                    style: TextStyle(fontSize: 24),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Popular in ${cityNotifier.value}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: kDark,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _explore(),
                    child: const Text(
                      'See All  →',
                      style: TextStyle(
                        color: Color(0xFF2457EB),
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 322,
              child: ValueListenableBuilder<String>(
                valueListenable: cityNotifier,
                builder: (_, city, __) => StreamBuilder<List<Property>>(
                  stream: Svc.properties(city, limit: 30),
                  builder: (_, snapshot) {
                    if (!snapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(color: kTeal),
                      );
                    }
                    // nearest first once we know where the user is
                    final listings = sortProps(snapshot.data!, 'Nearest', userPos.value)
                        .where((property) => property.active)
                        .take(8)
                        .toList();
                    if (listings.isEmpty) {
                      return const Center(
                        child: Text('No popular stays in this city yet'),
                      );
                    }
                    return ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                      itemCount: listings.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (_, index) => _propertyCard(listings[index]),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            _flatmateBanner(),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: LayoutBuilder(
                builder: (_, constraints) => Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Why Choose Us?',
                        style: TextStyle(
                          color: kDark,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    if (constraints.maxWidth >= 340)
                      const Row(
                        children: [
                          Icon(Icons.verified, color: kTeal, size: 17),
                          SizedBox(width: 4),
                          Text(
                            'Trusted by 50K+ Users',
                            style: TextStyle(
                              color: kDark,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  _feature(Icons.verified_rounded, 'Verified\nListings',
                      const Color(0xFF2DC5A7)),
                  _feature(Icons.shield_rounded, 'Safe &\nSecure',
                      const Color(0xFF3EAA7A)),
                  _feature(Icons.chat_bubble_rounded, 'Direct\nChat',
                      const Color(0xFF2873E6)),
                  _feature(Icons.support_agent_rounded, '24x7\nSupport',
                      const Color(0xFFEB6A2C)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryCard(
    IconData icon,
    String title,
    String subtitle,
    Color iconColor,
    VoidCallback onTap,
  ) {
    final subtitleSize = MediaQuery.sizeOf(context).width < 360 ? 7.0 : 8.0;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            height: 128,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1A1B3A64),
                  blurRadius: 12,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              children: [
                const SizedBox(height: 8),
                Container(
                  width: 50,
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.08),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: iconColor, size: 38),
                ),
                const SizedBox(height: 5),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: kDark,
                    fontSize: title.length > 8 ? 11 : 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: kDark,
                      fontSize: subtitleSize,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Spacer(),
                Align(
                  alignment: Alignment.bottomRight,
                  child: Container(
                    width: 24,
                    height: 24,
                    margin: const EdgeInsets.only(right: 7, bottom: 5),
                    decoration: const BoxDecoration(
                      color: Color(0xFFF2F5FF),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.arrow_forward,
                        color: Color(0xFF2457EB), size: 17),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _heroBanner() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: LayoutBuilder(
        builder: (_, constraints) {
          final compact = constraints.maxWidth < 370;
          final imageWidth = compact ? 132.0 : 175.0;
          final leftWidth = constraints.maxWidth - imageWidth + 18;
          return Container(
            height: compact ? 178 : 188,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [Color(0xFF0D58C8), Color(0xFF205EEA)],
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  left: compact ? 14 : 18,
                  top: compact ? 18 : 22,
                  bottom: compact ? 14 : 18,
                  width: leftWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Find Your\nPerfect Stay',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: compact ? 20 : 24,
                          height: 1.05,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: 'in ',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: compact ? 18 : 21,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            TextSpan(
                              text: cityNotifier.value,
                              style: TextStyle(
                                color: const Color(0xFFFFD84D),
                                fontSize: compact ? 18 : 21,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'PG  •  Hostel  •  Flats  •  Flatmates',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: compact ? 9 : 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      ElevatedButton(
                        onPressed: () => _explore(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: kDark,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                        child: const Text(
                          'Explore Now  →',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  right: -12,
                  bottom: 0,
                  width: imageWidth,
                  height: compact ? 178 : 188,
                  child: ClipRRect(
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(90),
                    ),
                    child: Image.asset(
                      'assets/images/home_banner.png',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _propertyCard(Property property) {
    final photo = property.photos.isEmpty ? null : property.photos.first;
    final width = (MediaQuery.sizeOf(context).width * 0.66).clamp(220.0, 250.0);
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PropertyDetailsScreen(id: property.id),
        ),
      ),
      child: Container(
        width: width,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1A193A63),
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 150,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PropertyImage(photo),
                  if (property.verified)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 5),
                        decoration: BoxDecoration(
                          color: kTeal,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.verified, color: Colors.white, size: 14),
                            SizedBox(width: 4),
                            Text(
                              'Verified',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: SaveButton(property),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    property.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: kDark,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.location_on,
                          size: 15, color: Color(0xFF2457EB)),
                      Expanded(
                        child: Text(
                          property.distanceFrom(userPos.value) == null
                              ? property.locality
                              : '${property.locality} • ${property.distanceFrom(userPos.value)!.toStringAsFixed(1)} km',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: kDark,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      const Icon(Icons.star,
                          size: 15, color: Color(0xFFFFA000)),
                      const SizedBox(width: 3),
                      Text(
                        property.rating > 0
                            ? property.rating.toStringAsFixed(1)
                            : 'New',
                        style: const TextStyle(
                          color: kDark,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        property.reviewCount > 0
                            ? ' (${property.reviewCount} reviews)'
                            : '',
                        style: const TextStyle(
                          color: kGrey,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '₹${property.rent}',
                    style: const TextStyle(
                      color: Color(0xFF2457EB),
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _flatmateBanner() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: LayoutBuilder(
        builder: (_, constraints) {
          final compact = constraints.maxWidth < 350;
          return GestureDetector(
            onTap: () => widget.onTab(2),
            child: Container(
            height: compact ? 100 : 92,
            padding: EdgeInsets.fromLTRB(
                compact ? 10 : 14, 10, compact ? 6 : 10, 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFE3EAFE), Color(0xFFEDF2FF)],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFF9BB7FF)),
            ),
            child: Row(
              children: [
                Icon(Icons.handshake_rounded,
                    color: const Color(0xFF1F66D1), size: compact ? 32 : 38),
                SizedBox(width: compact ? 6 : 8),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Looking for a Flatmate?',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: kDark,
                          fontSize: compact ? 12 : 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Find compatible roommates near you',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: kDark,
                          fontSize: compact ? 9 : 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                ElevatedButton(
                  onPressed: () => widget.onTab(2),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2457EB),
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(
                        horizontal: compact ? 7 : 10, vertical: 8),
                    minimumSize: const Size(0, 38),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: Text(
                    compact ? 'Find  →' : 'Discover  →',
                    style: TextStyle(
                        fontSize: compact ? 9 : 10,
                        fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
          ));
        },
      ),
    );
  }

  Widget _feature(IconData icon, String label, Color color) {
    return Expanded(
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 30),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: kDark,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              height: 1.05,
            ),
          ),
        ],
      ),
    );
  }
}
