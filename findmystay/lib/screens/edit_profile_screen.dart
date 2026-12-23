import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../location.dart';
import '../models.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});
  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  AppUser? u;
  bool busy = false, looking = false;
  String photo = '', role = 'student', city = cityNotifier.value;
  final interests = <String>{};
  final name = TextEditingController(), age = TextEditingController(), occ = TextEditingController(),
      area = TextEditingController(), phone = TextEditingController(), bio = TextEditingController(),
      bmin = TextEditingController(), bmax = TextEditingController(), moveIn = TextEditingController();
  static const all = ['Fitness', 'Music', 'Travel', 'Reading', 'Gaming', 'Cooking', 'Movies', 'Sports', 'Art', 'Tech'];

  @override
  void initState() {
    super.initState();
    Svc.getPrivate().then((m) { if (mounted) setState(() => phone.text = (m['phone'] ?? '').toString()); });
    Svc.getUser(Svc.uid).then((x) {
      if (x == null || !mounted) return;
      setState(() {
        u = x; if (kCities.contains(x.city)) city = x.city; photo = x.photoUrl; looking = x.lookingForFlatmate; role = x.role.isEmpty ? 'student' : x.role;
        interests.addAll(x.interests);
        name.text = x.name; occ.text = x.occupation; area.text = x.area; bio.text = x.bio; moveIn.text = x.moveIn;
        if (x.age > 0) age.text = '${x.age}';
        if (x.budgetMin > 0) bmin.text = '${x.budgetMin}';
        if (x.budgetMax > 0) bmax.text = '${x.budgetMax}';
      });
    });
  }

  Future<void> _photo() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 70, maxWidth: 900);
    if (x == null) return;
    setState(() => busy = true);
    try {
      photo = await Svc.upload('avatars', File(x.path));
    } catch (_) {
      if (mounted) toast(context, 'Photo upload failed.');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _save() async {
    if (name.text.trim().isEmpty) return toast(context, 'Name is required.');
    setState(() => busy = true);
    try {
      await Svc.updateUser({
        'name': name.text.trim(), 'photoUrl': photo, 'role': role, 'occupation': occ.text.trim(),
        'area': area.text.trim(), 'bio': bio.text.trim(), 'moveIn': moveIn.text.trim(),
        'age': int.tryParse(age.text) ?? 0, 'budgetMin': int.tryParse(bmin.text) ?? 0,
        'budgetMax': int.tryParse(bmax.text) ?? 0, 'interests': interests.toList(),
        'lookingForFlatmate': looking, 'city': city,
      });
      await Svc.updatePrivate({'phone': phone.text.trim()});
      await Svc.me!.updateDisplayName(name.text.trim());
      chooseCity(city);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) toast(context, 'Could not save. Try again.');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Edit Profile', style: TextStyle(fontWeight: FontWeight.w800))),
        body: u == null
            ? const Center(child: CircularProgressIndicator(color: kTeal))
            : ListView(padding: const EdgeInsets.all(20), children: [
                Center(child: GestureDetector(onTap: busy ? null : _photo, child: Stack(children: [Avatar(photo, name.text, size: 96), const Positioned(right: 0, bottom: 0, child: CircleAvatar(radius: 14, backgroundColor: kDark, child: Icon(Icons.camera_alt, size: 14, color: Colors.white)))]))),
                const SizedBox(height: 20),
                tf(name, 'Full name'),
                PillSelect(const ['Student', 'Professional'], initial: role == 'student' ? 0 : 1, onChanged: (i) => role = i == 0 ? 'student' : 'professional'),
                const SizedBox(height: 14),
                tf(phone, 'Phone', kb: TextInputType.phone, prefix: '+91 '),
                tf(age, 'Age', kb: TextInputType.number),
                tf(occ, 'Occupation (e.g. Working Professional)'),
                tf(bio, 'About me', lines: 3),
                const Divider(height: 30),
                SwitchListTile(contentPadding: EdgeInsets.zero, activeColor: kTeal, title: const Text('Looking for a flatmate', style: TextStyle(fontWeight: FontWeight.w700)), subtitle: const Text('Show my profile in Flatmate matching'), value: looking, onChanged: (v) => setState(() => looking = v)),
                const SizedBox(height: 10),
                Row(children: [Expanded(child: tf(bmin, 'Budget min (₹)', kb: TextInputType.number)), const SizedBox(width: 10), Expanded(child: tf(bmax, 'Budget max (₹)', kb: TextInputType.number))]),
                DropdownButtonFormField<String>(
                  value: city,
                  items: [for (final c in kCities) DropdownMenuItem(value: c, child: Text(c))],
                  onChanged: (v) => setState(() => city = v ?? city),
                  decoration: InputDecoration(labelText: 'City', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
                ),
                const SizedBox(height: 14),
                tf(area, 'Preferred area (e.g. South Delhi)'),
                tf(moveIn, 'Move-in (e.g. Next Month)'),
                Wrap(spacing: 8, runSpacing: 8, children: [for (final t in all) FilterChip(label: Text(t), selected: interests.contains(t), selectedColor: kMintBg, checkmarkColor: kTeal, onSelected: (v) => setState(() => v ? interests.add(t) : interests.remove(t)))]),
                const SizedBox(height: 24),
                busy ? const Center(child: CircularProgressIndicator(color: kTeal)) : PrimaryButton('Save', arrow: false, onTap: _save),
              ]),
      );
}
