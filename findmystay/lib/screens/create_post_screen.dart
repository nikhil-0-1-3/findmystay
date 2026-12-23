import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../location.dart';
import '../models.dart';
import '../services.dart';
import '../services/mobile_api.dart';
import '../theme.dart';
import '../widgets.dart';

class CreatePostScreen extends StatefulWidget {
  const CreatePostScreen({super.key});
  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  String kind = 'have_room', gender = 'Any', occupation = 'Any', city = cityNotifier.value;
  bool busy = false, locating = false;
  final roomPhotos = <XFile>[], selfPhotos = <XFile>[];
  DateTime? moveIn;
  Pos? pos;
  final title = TextEditingController(), rent = TextEditingController(), locality = TextEditingController(),
      address = TextEditingController(), desc = TextEditingController();
  bool get have => kind == 'have_room';

  Future<void> _pick(List<XFile> target, int max) async {
    final l = await ImagePicker().pickMultiImage(imageQuality: 70, maxWidth: 1600);
    if (l.isNotEmpty) setState(() => target.addAll(l.take(max - target.length)));
  }

  Future<void> _gps() async {
    setState(() => locating = true);
    final r = await locate(setCity: false);
    if (r != LocResult.ok) {
      if (mounted) { setState(() => locating = false); toast(context, 'Could not get your location. Check permissions.'); }
      return;
    }
    final here = userPos.value!;
    final pm = await reverseGeocode(here);
    if (!mounted) return;
    setState(() {
      pos = here;
      final c = nearestCity(here);
      if (c != null) city = c;
      if (pm != null) {
        if (locality.text.isEmpty) locality.text = (pm.subLocality?.isNotEmpty == true ? pm.subLocality : pm.locality) ?? '';
        if (address.text.isEmpty) address.text = [pm.street, pm.subLocality].where((x) => x != null && x.isNotEmpty).join(', ');
      }
      locating = false;
    });
  }

  Future<void> _publish() async {
    String? e;
    if (title.text.trim().length < 3) e = 'Enter a title.';
    else if ((int.tryParse(rent.text) ?? -1) < 0) e = have ? 'Enter the monthly rent.' : 'Enter your monthly budget.';
    else if (locality.text.trim().isEmpty) e = 'Enter the locality.';
    else if (have && roomPhotos.isEmpty) e = 'Add at least one photo of the room.';
    else if (!have && selfPhotos.isEmpty) e = 'Add at least one photo of yourself.';
    if (e != null) return toast(context, e);
    setState(() => busy = true);
    try {
      Future<List<String>> up(List<XFile> l) async => [
            for (final image in l) await Svc.upload('posts', File(image.path)),
          ];
      final room = await up(roomPhotos);
      final self = await up(selfPhotos);
      pos ??= await forwardGeocode('${address.text}, ${locality.text}, $city');
      await Svc.createPost({
        'kind': kind, 'title': title.text.trim(), 'description': desc.text.trim(), 'rent': int.parse(rent.text),
        'city': city, 'locality': locality.text.trim(), 'address': address.text.trim(),
        'gender': gender, 'occupation': occupation, 'roomPhotos': room, 'selfPhotos': self,
        'lat': pos?.lat, 'lng': pos?.lng, 'moveIn': moveIn?.toIso8601String(),
      });
      if (mounted) { toast(context, 'Your post is live!'); Navigator.pop(context); }
    } catch (e) {
      debugPrint('Publish failed: $e');
      if (mounted) toast(context, e is MobileApiException ? e.message : 'Could not publish. Check your connection and try again.');
    }
    if (mounted) setState(() => busy = false);
  }

  Widget _label(String t) => Padding(padding: const EdgeInsets.only(bottom: 8, top: 8), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)));

  Widget _kindCard(String k, IconData i, String t, String s) => Expanded(
        child: GestureDetector(
          onTap: () => setState(() => kind = k),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: kind == k ? kMintBg : Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kind == k ? kTeal : const Color(0xFFE4E9EC), width: 1.4)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(i, color: kDark), const SizedBox(height: 6), Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)), Text(s, style: const TextStyle(fontSize: 11, color: kGrey))]),
          ),
        ),
      );

  Widget _photos(String label, List<XFile> l, int max) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _label('$label (${l.length}/$max)'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (int i = 0; i < l.length; i++)
            Stack(children: [
              ClipRRect(borderRadius: BorderRadius.circular(12), child: kIsWeb ? Image.network(l[i].path, width: 90, height: 90, fit: BoxFit.cover) : Image.file(File(l[i].path), width: 90, height: 90, fit: BoxFit.cover)),
              Positioned(right: 2, top: 2, child: GestureDetector(onTap: () => setState(() => l.removeAt(i)), child: const CircleAvatar(radius: 11, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 14, color: Colors.white)))),
            ]),
          if (l.length < max)
            GestureDetector(
              onTap: () => _pick(l, max),
              child: Container(width: 90, height: 90, decoration: BoxDecoration(color: kField, borderRadius: BorderRadius.circular(12)), child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.add_a_photo_outlined), Text('Add', style: TextStyle(fontSize: 10, color: kGrey))])),
            ),
        ]),
      ]);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('New roommate post', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
        body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
          Row(children: [
            _kindCard('have_room', Icons.meeting_room_outlined, 'I have a room', 'Need a roommate to share'),
            const SizedBox(width: 12),
            _kindCard('need_room', Icons.search, 'I need a room', 'Looking for a room / roommate'),
          ]),
          const SizedBox(height: 16),
          tf(title, have ? 'Title (e.g. Spacious room in Sector 62, Noida)' : 'Title (e.g. Student looking for a room near DU)'),
          tf(rent, have ? 'Monthly rent for the room (₹)' : 'Your monthly budget (₹)', kb: TextInputType.number),
          Row(children: [
            Expanded(child: OutlinedButton.icon(onPressed: locating ? null : _gps, icon: const Icon(Icons.my_location, size: 18), label: Text(pos == null ? 'Use my location' : 'Location pinned ✓'))),
          ]),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: city,
            items: [for (final c in kCities) DropdownMenuItem(value: c, child: Text(c))],
            onChanged: (v) => setState(() => city = v ?? city),
            decoration: InputDecoration(labelText: 'City', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
          ),
          const SizedBox(height: 14),
          tf(locality, have ? 'Locality of the room' : 'Preferred locality'),
          if (have) tf(address, 'Address (optional)', lines: 2),
          _label('Roommate preference'),
          const Text('Gender', style: TextStyle(color: kGrey, fontSize: 12)),
          const SizedBox(height: 6),
          PillSelect(const ['Any', 'Male', 'Female'], initial: ['Any', 'Male', 'Female'].indexOf(gender), onChanged: (i) => gender = ['Any', 'Male', 'Female'][i]),
          const SizedBox(height: 10),
          const Text('Occupation', style: TextStyle(color: kGrey, fontSize: 12)),
          const SizedBox(height: 6),
          PillSelect(const ['Any', 'Student', 'Professional'], initial: ['Any', 'Student', 'Professional'].indexOf(occupation), onChanged: (i) => occupation = ['Any', 'Student', 'Professional'][i]),
          const SizedBox(height: 14),
          tf(desc, have ? 'Describe the room, flat, rules, who you are...' : 'Tell people about yourself and what you need', lines: 4),
          if (have) _photos('Room photos', roomPhotos, 6),
          _photos(have ? 'Photos of yourself (recommended)' : 'Photos of yourself', selfPhotos, 4),
          _label('Move-in date'),
          GestureDetector(
            onTap: () async {
              final d = await showDatePicker(context: context, initialDate: moveIn ?? DateTime.now(), firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)));
              if (d != null) setState(() => moveIn = d);
            },
            child: Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE4E9EC))),
              child: Row(children: [const Icon(Icons.calendar_today_outlined, size: 18, color: kGrey), const SizedBox(width: 10), Text(moveIn == null ? 'Select date (optional)' : '${moveIn!.day}/${moveIn!.month}/${moveIn!.year}', style: const TextStyle(color: kGrey))]),
            ),
          ),
          const SizedBox(height: 24),
          busy ? const Center(child: CircularProgressIndicator(color: kTeal)) : PrimaryButton('Publish post', arrow: false, onTap: _publish),
        ]),
      );
}
