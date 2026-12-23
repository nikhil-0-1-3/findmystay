import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../location.dart';
import '../models.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets.dart';

class ListPropertyScreen extends StatefulWidget {
  final Property? edit;
  const ListPropertyScreen({super.key, this.edit});
  @override
  State<ListPropertyScreen> createState() => _ListPropertyScreenState();
}

class _ListPropertyScreenState extends State<ListPropertyScreen> {
  int step = 0;
  bool busy = false, locating = false;
  String type = 'Flat', gender = 'Any', furnishing = 'Furnished', city = cityNotifier.value;
  final amenities = <String>{};
  final photos = <XFile>[];
  final oldPhotos = <String>[];
  Pos? pos;
  DateTime? date;
  final title = TextEditingController(), rent = TextEditingController(), deposit = TextEditingController(),
      address = TextEditingController(), locality = TextEditingController(), desc = TextEditingController(),
      single = TextEditingController(), dbl = TextEditingController(), triple = TextEditingController(),
      contact = TextEditingController();
  static const allAmenities = ['WiFi', 'AC', 'Meals', 'Laundry', 'Parking', 'Power Backup'];
  int get photoCount => photos.length + oldPhotos.length;

  @override
  void initState() {
    super.initState();
    final p = widget.edit;
    if (p != null) {
      type = p.type; gender = p.gender; furnishing = p.furnishing.isEmpty ? 'Furnished' : p.furnishing;
      city = kCities.contains(p.city) ? p.city : city;
      amenities.addAll(p.amenities); oldPhotos.addAll(p.photos);
      title.text = p.title; rent.text = '${p.rent}'; deposit.text = p.deposit > 0 ? '${p.deposit}' : '';
      address.text = p.address; locality.text = p.locality; desc.text = p.description; contact.text = p.contactPhone;
      single.text = p.rooms['Single Sharing']?.toString() ?? '';
      dbl.text = p.rooms['Double Sharing']?.toString() ?? '';
      triple.text = p.rooms['Triple Sharing']?.toString() ?? '';
      date = p.availableFrom;
      if (p.lat != null && p.lng != null) pos = Pos(p.lat!, p.lng!);
    }
  }

  bool _validStep() {
    String? e;
    if (step == 0 && title.text.trim().length < 3) e = 'Enter a title for your listing.';
    if (step == 1 && photoCount == 0) e = 'Add at least one photo.';
    if (step == 2 && (int.tryParse(rent.text) ?? 0) <= 0) e = 'Enter a valid monthly rent.';
    if (step == 2 && contact.text.trim().isNotEmpty && contact.text.replaceAll(RegExp(r'\D'), '').length < 10) e = 'Enter a valid 10-digit phone number.';
    if (step == 3 && (locality.text.trim().isEmpty || address.text.trim().isEmpty)) e = 'Enter the locality and address.';
    if (e != null) toast(context, e);
    return e == null;
  }

  Future<void> _pick() async {
    final l = await ImagePicker().pickMultiImage(imageQuality: 70, maxWidth: 1600);
    if (l.isNotEmpty) setState(() => photos.addAll(l.take(8 - photoCount)));
  }

  Future<void> _useGps() async {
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
        if (address.text.isEmpty) address.text = [pm.street, pm.subLocality, pm.locality].where((x) => x != null && x.isNotEmpty).join(', ');
      }
      locating = false;
    });
  }

  Future<void> _findFromAddress() async {
    final q = '${address.text}, ${locality.text}, $city';
    setState(() => locating = true);
    final p = await forwardGeocode(q);
    if (!mounted) return;
    setState(() { locating = false; if (p != null) pos = p; });
    toast(context, p == null ? 'Could not find that address. Try adding more detail.' : 'Location pinned from address.');
  }

  Future<void> _publish() async {
    if (!_validStep()) return;
    setState(() => busy = true);
    try {
      final urls = [...oldPhotos];
      for (var i = 0; i < photos.length; i++) {
        urls.add(await Svc.upload('properties', File(photos[i].path)));
      }
      pos ??= await forwardGeocode('${address.text}, ${locality.text}, $city');
      int? n(TextEditingController c) => int.tryParse(c.text);
      final data = <String, dynamic>{
        'title': title.text.trim(), 'type': type, 'gender': gender, 'furnishing': furnishing,
        'amenities': amenities.toList(), 'photos': urls, 'rent': n(rent), 'deposit': n(deposit) ?? 0,
        'rooms': {
          if (n(single) != null) 'Single Sharing': n(single),
          if (n(dbl) != null) 'Double Sharing': n(dbl),
          if (n(triple) != null) 'Triple Sharing': n(triple),
        },
        'city': city, 'locality': locality.text.trim(), 'address': address.text.trim(),
        'description': desc.text.trim(), 'contactPhone': contact.text.replaceAll(RegExp(r'\D'), ''),
        'lat': pos?.lat, 'lng': pos?.lng,
        'availableFrom': date?.toIso8601String(),
      };
      if (widget.edit != null) {
        await Svc.updateProperty(widget.edit!.id, data);
      } else {
        await Svc.createProperty(data);
      }
      if (mounted) {
        toast(context, widget.edit != null ? 'Listing updated.' : 'Listing published! Request verification from My Listings.');
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) toast(context, 'Could not save. Check your connection and try again.');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.edit != null ? 'Edit Listing' : 'List Your Flat / Room', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Row(children: [
              for (int i = 0; i < 4; i++) ...[
                Container(width: 12, height: 12, decoration: BoxDecoration(shape: BoxShape.circle, color: i <= step ? kDark : const Color(0xFFD5DCDF))),
                if (i < 3) Expanded(child: Container(height: 2, color: i < step ? kTeal : const Color(0xFFD5DCDF))),
              ]
            ]),
          ),
          Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), children: [_stepBody()])),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Row(children: [
                if (step > 0) Expanded(child: OutlinedButton(onPressed: busy ? null : () => setState(() => step--), child: const Text('Back'))),
                if (step > 0) const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: busy
                      ? const Center(child: CircularProgressIndicator(color: kTeal))
                      : PrimaryButton(step == 3 ? (widget.edit != null ? 'Save changes' : 'Publish') : 'Continue', arrow: step < 3, onTap: () {
                          if (!_validStep()) return;
                          step == 3 ? _publish() : setState(() => step++);
                        }),
                ),
              ]),
            ),
          ),
        ]),
      );

  Widget _label(String t) => Padding(padding: const EdgeInsets.only(bottom: 10, top: 6), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)));

  Widget _thumb(Widget img, VoidCallback remove) => Stack(children: [
        ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: 100, height: 100, child: img)),
        Positioned(right: 2, top: 2, child: GestureDetector(onTap: remove, child: const CircleAvatar(radius: 11, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 14, color: Colors.white)))),
      ]);

  Widget _stepBody() {
    switch (step) {
      case 0:
        const types = ['Flat', 'Room'], genders = ['Any', 'Boys', 'Girls'], furn = ['Furnished', 'Semi', 'Unfurnished'];
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(color: kMintBg, borderRadius: BorderRadius.circular(12)),
            child: const Text('Flat owners and individuals can list here. PG & hostel owners: our team adds and verifies your listing for you — email us from Settings → Help & Support.', style: TextStyle(fontSize: 12, height: 1.4)),
          ),
          _label('Property Type'),
          PillSelect(types, initial: types.indexOf(type).clamp(0, 1), onChanged: (i) => type = types[i]),
          const SizedBox(height: 16),
          tf(title, 'Listing title (e.g. 2BHK flat in Sector 62)'),
          _label('Suitable for'),
          PillSelect(genders, initial: genders.indexOf(gender).clamp(0, 2), onChanged: (i) => gender = genders[i]),
          _label('Furnishing'),
          PillSelect(furn, initial: furn.indexOf(furnishing).clamp(0, 2), onChanged: (i) => furnishing = furn[i]),
        ]);
      case 1:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _label('Photos ($photoCount/8)'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (int i = 0; i < oldPhotos.length; i++) _thumb(PropertyImage(oldPhotos[i]), () => setState(() => oldPhotos.removeAt(i))),
            for (int i = 0; i < photos.length; i++) _thumb(kIsWeb ? Image.network(photos[i].path, fit: BoxFit.cover) : Image.file(File(photos[i].path), fit: BoxFit.cover), () => setState(() => photos.removeAt(i))),
            if (photoCount < 8)
              GestureDetector(
                onTap: _pick,
                child: Container(width: 100, height: 100, decoration: BoxDecoration(color: kField, borderRadius: BorderRadius.circular(12)), child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.add, size: 28), Text('Add Photos', style: TextStyle(fontSize: 10, color: kGrey))])),
              ),
          ]),
        ]);
      case 2:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          tf(rent, 'Monthly Rent (₹)', kb: TextInputType.number),
          tf(deposit, 'Security deposit (₹, optional)', kb: TextInputType.number),
          tf(contact, 'Contact phone shown to seekers (optional)', kb: TextInputType.phone, prefix: '+91 '),
          _label('Room options (optional)'),
          tf(single, 'Single sharing rent (₹)', kb: TextInputType.number),
          tf(dbl, 'Double sharing rent (₹)', kb: TextInputType.number),
          tf(triple, 'Triple sharing rent (₹)', kb: TextInputType.number),
          _label('Amenities'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final a in allAmenities)
              FilterChip(label: Text(a), selected: amenities.contains(a), selectedColor: kMintBg, checkmarkColor: kTeal, onSelected: (v) => setState(() => v ? amenities.add(a) : amenities.remove(a))),
          ]),
        ]);
      default:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _label('Location'),
          Row(children: [
            Expanded(child: OutlinedButton.icon(onPressed: locating ? null : _useGps, icon: const Icon(Icons.my_location, size: 18), label: const Text('Use my location'))),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton.icon(onPressed: locating ? null : _findFromAddress, icon: const Icon(Icons.search, size: 18), label: const Text('From address'))),
          ]),
          if (locating) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator(color: kTeal)),
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 12),
            child: Row(children: [
              Icon(pos == null ? Icons.location_off : Icons.check_circle, size: 16, color: pos == null ? kGrey : kTeal),
              const SizedBox(width: 6),
              Text(pos == null ? 'Not pinned yet — pin it so seekers see distance & directions' : 'Pinned (${pos!.lat.toStringAsFixed(4)}, ${pos!.lng.toStringAsFixed(4)})', style: const TextStyle(fontSize: 12, color: kGrey)),
            ]),
          ),
          DropdownButtonFormField<String>(
            value: city,
            items: [for (final c in kCities) DropdownMenuItem(value: c, child: Text(c))],
            onChanged: (v) => setState(() => city = v ?? city),
            decoration: InputDecoration(labelText: 'City', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
          ),
          const SizedBox(height: 14),
          tf(locality, 'Locality (e.g. Mukherjee Nagar)'),
          tf(address, 'Full address', lines: 2),
          tf(desc, 'Description', lines: 4),
          _label('Available From'),
          GestureDetector(
            onTap: () async {
              final d = await showDatePicker(context: context, initialDate: date ?? DateTime.now(), firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)));
              if (d != null) setState(() => date = d);
            },
            child: Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE4E9EC))),
              child: Row(children: [
                const Icon(Icons.calendar_today_outlined, size: 18, color: kGrey),
                const SizedBox(width: 10),
                Text(date == null ? 'Select Date' : '${date!.day}/${date!.month}/${date!.year}', style: const TextStyle(color: kGrey)),
              ]),
            ),
          ),
        ]);
    }
  }
}
