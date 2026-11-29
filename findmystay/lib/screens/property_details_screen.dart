import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import '../models.dart';
import '../services.dart';
import '../services/mobile_api.dart';
import '../theme.dart';
import 'package:url_launcher/url_launcher.dart';
import '../location.dart';
import '../widgets.dart';
import 'chat_room_screen.dart';

const _icons = {
  'AC': Icons.ac_unit,
  'WiFi': Icons.wifi,
  'Meals': Icons.restaurant,
  'Laundry': Icons.local_laundry_service,
  'Parking': Icons.local_parking,
  'Power Backup': Icons.bolt
};

class PropertyDetailsScreen extends StatefulWidget {
  final String id;
  const PropertyDetailsScreen({super.key, required this.id});
  @override
  State<PropertyDetailsScreen> createState() => _PropertyDetailsScreenState();
}

class _PropertyDetailsScreenState extends State<PropertyDetailsScreen> {
  int page = 0;
  bool busy = false;

  Future<void> _chat(Property p) async {
    if (!await requireAuth(context, 'chat with the owner')) return;
    final id = await Svc.openChat(p.ownerId, propertyId: p.id, title: p.title);
    if (mounted)
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => ChatRoomScreen(
                  chatId: id, otherUid: p.ownerId, title: p.title)));
  }

  Future<void> _book(Property p) async {
    if (!await requireAuth(context, 'book a visit') || !mounted) return;
    final now = DateTime.now();
    final d = await showDatePicker(
        context: context,
        initialDate: now.add(const Duration(days: 1)),
        firstDate: now,
        lastDate: now.add(const Duration(days: 60)));
    if (d == null || !mounted) return;
    final t = await showTimePicker(
        context: context, initialTime: const TimeOfDay(hour: 17, minute: 0));
    if (t == null || !mounted) return;
    final when = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    if (when.isBefore(now)) return toast(context, 'Pick a time in the future.');
    setState(() => busy = true);
    try {
      final chat = await Svc.bookVisit(p, when);
      if (mounted) {
        toast(context,
            'Visit requested for ${DateFormat('d MMM, h:mm a').format(when)}');
        Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => ChatRoomScreen(
                    chatId: chat, otherUid: p.ownerId, title: p.title)));
      }
    } catch (_) {
      if (mounted) toast(context, 'Could not book the visit. Try again.');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _review(Property p) async {
    if (!await requireAuth(context, 'write a review') || !mounted) return;
    int stars = 5;
    final text = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Rate this place'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (int i = 1; i <= 5; i++)
                IconButton(
                    onPressed: () => set(() => stars = i),
                    icon: Icon(i <= stars ? Icons.star : Icons.star_border,
                        color: Colors.amber)),
            ]),
            TextField(
                controller: text,
                maxLines: 3,
                decoration:
                    const InputDecoration(hintText: 'Share your experience')),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Cancel')),
            TextButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Submit')),
          ],
        ),
      ),
    );
    if (ok == true) {
      try {
        await Svc.addReview(p.id, stars, text.text.trim());
      } catch (_) {
        if (mounted) toast(context, 'Could not submit review.');
      }
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<Property?>(
        stream: Svc.property(widget.id),
        builder: (context, s) {
          if (s.connectionState == ConnectionState.waiting)
            return const Scaffold(
                body: Center(child: CircularProgressIndicator(color: kTeal)));
          final p = s.data;
          if (p == null)
            return Scaffold(
                appBar: AppBar(),
                body: const EmptyState(Icons.home_work_outlined,
                    'This listing is no longer available.'));
          final mine = !Svc.isGuest && p.ownerId == Svc.uid;
          final photos = p.photos.isEmpty ? <String>[''] : p.photos;
          return Scaffold(
            body: Column(children: [
              Stack(children: [
                SizedBox(
                  height: 270,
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
                    _round(Icons.flag_outlined,
                        () => reportDialog(context, 'property', p.id)),
                    const SizedBox(width: 8),
                    _round(
                        Icons.ios_share,
                        () => Share.share(
                            '${p.title} – ₹${p.rent}/month at ${p.locality}. Find it on FindMyStay: $kPlayUrl')),
                    const SizedBox(width: 8),
                    SaveButton(p),
                  ]),
                ),
                Positioned(
                  right: 14,
                  bottom: 26,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(14)),
                    child: Text('${page + 1} / ${photos.length}',
                        style:
                            const TextStyle(color: Colors.white, fontSize: 12)),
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
                          Row(children: [
                            Expanded(
                                child: Text(p.title,
                                    style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800))),
                            if (p.verified)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                    color: kMintBg,
                                    borderRadius: BorderRadius.circular(8)),
                                child: const Row(children: [
                                  Icon(Icons.verified, color: kTeal, size: 14),
                                  SizedBox(width: 4),
                                  Text('Verified',
                                      style: TextStyle(
                                          color: kTeal,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12)),
                                ]),
                              ),
                          ]),
                          const SizedBox(height: 4),
                          Row(children: [
                            const Icon(Icons.star,
                                color: Colors.amber, size: 16),
                            Text(
                                p.reviewCount == 0
                                    ? ' No reviews yet'
                                    : ' ${p.rating.toStringAsFixed(1)} (${p.reviewCount} reviews)',
                                style: const TextStyle(color: kGrey)),
                          ]),
                          const SizedBox(height: 10),
                          RichText(
                              text: TextSpan(children: [
                            TextSpan(
                                text:
                                    '₹${NumberFormat.decimalPattern('en_IN').format(p.rent)}',
                                style: const TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.w800,
                                    color: kInk)),
                            const TextSpan(
                                text: ' /month',
                                style: TextStyle(color: kGrey, fontSize: 14)),
                          ])),
                          if (p.deposit > 0)
                            Text(
                                'Deposit ₹${NumberFormat.decimalPattern('en_IN').format(p.deposit)}',
                                style: const TextStyle(
                                    color: kGrey, fontSize: 12)),
                          const SizedBox(height: 6),
                          Row(children: [
                            const Icon(Icons.location_on,
                                size: 15, color: kTeal),
                            Expanded(
                                child: Text(
                                    ' ${p.address.isEmpty ? p.locality : p.address}, ${p.city}',
                                    style: const TextStyle(
                                        fontSize: 12, color: kGrey))),
                          ]),
                          const SizedBox(height: 14),
                          Wrap(spacing: 8, runSpacing: 8, children: [
                            for (final a in p.amenities)
                              _am(_icons[a] ?? Icons.check_circle_outline, a),
                            _am(Icons.wc,
                                p.gender == 'Any' ? 'Boys & Girls' : p.gender),
                            if (p.furnishing.isNotEmpty)
                              _am(Icons.chair_alt, p.furnishing),
                          ]),
                          const SizedBox(height: 18),
                          Text('About this ${p.type}',
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 6),
                          Text(
                              p.description.isEmpty
                                  ? 'No description provided.'
                                  : p.description,
                              style:
                                  const TextStyle(color: kGrey, height: 1.4)),
                          if (p.availableFrom != null) ...[
                            const SizedBox(height: 8),
                            Text(
                                'Available from ${DateFormat('d MMM yyyy').format(p.availableFrom!)}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                          ],
                          _locationSection(p),
                          if (p.rooms.isNotEmpty) ...[
                            const SizedBox(height: 18),
                            const Text('Room Options',
                                style: TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 8),
                            for (final e in p.rooms.entries)
                              _room(e.key,
                                  '₹${NumberFormat.decimalPattern('en_IN').format(e.value)}/m'),
                          ],
                          const SizedBox(height: 18),
                          Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Reviews',
                                    style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800)),
                                if (!mine)
                                  TextButton(
                                      onPressed: () => _review(p),
                                      child: const Text('Write a review')),
                              ]),
                          StreamBuilder<ApiQuerySnapshot>(
                            stream: Svc.reviews(p.id),
                            builder: (c, rs) {
                              final docs = rs.data?.docs ?? [];
                              if (docs.isEmpty)
                                return const Text('Be the first to review.',
                                    style: TextStyle(color: kGrey));
                              return Column(children: [
                                for (final d in docs)
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Row(children: [
                                      Text(d['name'] ?? 'User',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700)),
                                      const Spacer(),
                                      const Icon(Icons.star,
                                          size: 14, color: Colors.amber),
                                      Text(' ${d['stars']}'),
                                    ]),
                                    subtitle:
                                        (d['text'] ?? '').toString().isEmpty
                                            ? null
                                            : Text(d['text']),
                                  ),
                              ]);
                            },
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
                      ? const Text('This is your listing',
                          style: TextStyle(color: kGrey))
                      : p.managed
                          ? _managedBar(p)
                          : Row(children: [
                              Expanded(
                                child: SizedBox(
                                  height: 50,
                                  child: OutlinedButton(
                                    onPressed: () => _chat(p),
                                    style: OutlinedButton.styleFrom(
                                        foregroundColor: kDark,
                                        side: const BorderSide(
                                            color: kDark, width: 1.5),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(25))),
                                    child: const Text('Chat',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 16)),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: SizedBox(
                                  height: 50,
                                  child: ElevatedButton(
                                    onPressed: busy ? null : () => _book(p),
                                    style: ElevatedButton.styleFrom(
                                        backgroundColor: kTeal,
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(25))),
                                    child: busy
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white))
                                        : const Text('Book Visit',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 16)),
                                  ),
                                ),
                              ),
                            ]),
                ),
              ),
            ]),
          );
        },
      );

  Future<void> _enquire(Property p) async {
    if (!await requireAuth(context, 'send an enquiry') || !mounted) return;
    final phone = TextEditingController(
        text: ((await Svc.getPrivate())['phone'] ?? '').toString());
    final msg = TextEditingController(
        text:
            'Hi, I am interested in ${p.title}. Please share availability and details.');
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Send enquiry'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              decoration:
                  const InputDecoration(labelText: 'Your phone number')),
          TextField(
              controller: msg,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Message')),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Send'))
        ],
      ),
    );
    if (ok != true) return;
    if (phone.text.replaceAll(RegExp(r'\D'), '').length < 10) {
      if (mounted) toast(context, 'Enter a valid phone number.');
      return;
    }
    try {
      await Svc.updatePrivate({'phone': phone.text.trim()});
      await Svc.createEnquiry(p, msg.text.trim(), phone.text.trim());
      if (mounted)
        toast(context, 'Enquiry sent. Our team will contact you shortly.');
    } catch (_) {
      if (mounted) toast(context, 'Could not send the enquiry.');
    }
  }

  Widget _managedBar(Property p) {
    var phone = p.contactPhone.replaceAll(RegExp(r'\D'), '');
    if (phone.length == 10) phone = '91$phone';
    return Row(children: [
      if (phone.isNotEmpty) ...[
        Expanded(
          child: SizedBox(
            height: 50,
            child: OutlinedButton.icon(
              onPressed: () => _open('tel:+$phone'),
              icon: const Icon(Icons.call),
              label: const Text('Call',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              style: OutlinedButton.styleFrom(
                  foregroundColor: kDark,
                  side: const BorderSide(color: kDark, width: 1.5),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25))),
            ),
          ),
        ),
        const SizedBox(width: 12),
      ],
      Expanded(
        child: SizedBox(
          height: 50,
          child: ElevatedButton(
            onPressed: () => _enquire(p),
            style: ElevatedButton.styleFrom(
                backgroundColor: kTeal,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25))),
            child: const Text('Enquire now',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          ),
        ),
      ),
    ]);
  }

  Future<void> _open(String url) async {
    if (!await launchUrl(Uri.parse(url),
            mode: LaunchMode.externalApplication) &&
        mounted) toast(context, 'Could not open that.');
  }

  Widget _locationSection(Property p) {
    final d = p.distanceFrom(userPos.value);
    final dest = p.lat != null
        ? '${p.lat},${p.lng}'
        : Uri.encodeComponent('${p.address}, ${p.locality}, ${p.city}');
    var phone = p.contactPhone.replaceAll(RegExp(r'\D'), '');
    if (phone.length == 10) phone = '91$phone';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 18),
      const Text('Location',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: kField, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${p.address.isEmpty ? p.locality : p.address}, ${p.city}'),
          if (d != null)
            Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                    '${d < 1 ? '${(d * 1000).round()} m' : '${d.toStringAsFixed(1)} km'} from you',
                    style: const TextStyle(
                        color: kTeal, fontWeight: FontWeight.w700))),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
                child: OutlinedButton.icon(
                    onPressed: () => _open(
                        'https://www.google.com/maps/dir/?api=1&destination=$dest'),
                    icon: const Icon(Icons.directions, size: 18),
                    label: const Text('Directions'))),
            const SizedBox(width: 8),
            Expanded(
                child: OutlinedButton.icon(
                    onPressed: () => _open(
                        'https://www.google.com/maps/search/?api=1&query=$dest'),
                    icon: const Icon(Icons.map_outlined, size: 18),
                    label: const Text('View map'))),
          ]),
          if (phone.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(children: [
                Expanded(
                    child: OutlinedButton.icon(
                        onPressed: () => _open('tel:+$phone'),
                        icon: const Icon(Icons.call, size: 18),
                        label: const Text('Call'))),
                const SizedBox(width: 8),
                Expanded(
                    child: OutlinedButton.icon(
                        onPressed: () => _open(
                            'https://wa.me/$phone?text=${Uri.encodeComponent('Hi, I saw your listing "${p.title}" on FindMyStay.')}'),
                        icon: const Icon(Icons.chat, size: 18),
                        label: const Text('WhatsApp'))),
              ]),
            ),
        ]),
      ),
    ]);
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
  Widget _am(IconData i, String l) => Container(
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
  Widget _room(String a, String b) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: kField, borderRadius: BorderRadius.circular(12)),
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(a, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(b, style: const TextStyle(fontWeight: FontWeight.w800))
        ]),
      );
}
