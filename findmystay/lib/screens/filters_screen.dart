import 'package:flutter/material.dart';
import '../location.dart';
import '../models.dart';
import '../theme.dart';

class FiltersScreen extends StatefulWidget {
  final Filters initial;
  final List<Property> all;
  const FiltersScreen({super.key, required this.initial, required this.all});
  @override
  State<FiltersScreen> createState() => _FiltersScreenState();
}

class _FiltersScreenState extends State<FiltersScreen> {
  late Filters f = widget.initial;
  int resets = 0;
  static const types = ['Any', 'PG', 'Hostel', 'Flat', 'Room'];
  static const genders = ['Any', 'Boys', 'Girls'];
  static const furn = ['Any', 'Furnished', 'Semi'];
  static const amen = {'WiFi': Icons.wifi, 'AC': Icons.ac_unit, 'Meals': Icons.restaurant, 'Laundry': Icons.local_laundry_service, 'Parking': Icons.local_parking};

  @override
  Widget build(BuildContext context) {
    final count = widget.all.where((p) => f.matches(p, userPos.value)).length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Search Filters', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        actions: [
          TextButton(
            onPressed: () => setState(() {
              f = Filters()..query = f.query;
              resets++;
            }),
            child: const Text('Reset', style: TextStyle(color: kTeal, decoration: TextDecoration.underline)),
          ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: ListView(key: ValueKey(resets), padding: const EdgeInsets.fromLTRB(20, 4, 20, 16), children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('Rent Range', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              Text('₹${(f.minRent / 1000).round()}k – ₹${(f.maxRent / 1000).round()}k', style: const TextStyle(fontWeight: FontWeight.w600)),
            ]),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(activeTrackColor: kDark, inactiveTrackColor: kMint, thumbColor: Colors.white, overlayColor: Colors.transparent),
              child: RangeSlider(
                values: RangeValues(f.minRent, f.maxRent), min: 2000, max: 50000, divisions: 48,
                onChanged: (v) => setState(() { f.minRent = v.start; f.maxRent = v.end; }),
              ),
            ),
            const SizedBox(height: 10),
            _label('Property Type'),
            PillSelect(types, initial: types.indexOf(f.type), onChanged: (i) => setState(() => f.type = types[i])),
            const SizedBox(height: 20),
            _label('Gender Preference'),
            PillSelect(genders, initial: genders.indexOf(f.gender), onChanged: (i) => setState(() => f.gender = genders[i])),
            const SizedBox(height: 20),
            _label('Furnishing'),
            PillSelect(furn, initial: furn.indexOf(f.furnishing), onChanged: (i) => setState(() => f.furnishing = furn[i])),
            const SizedBox(height: 20),
            _label('Distance from you'),
            if (userPos.value == null)
              const Text('Turn on location (Explore → Use my location) to filter by distance.', style: TextStyle(color: kGrey, fontSize: 12))
            else ...[
              Text(f.maxKm == 0 ? 'Any distance' : 'Within ${f.maxKm.round()} km', style: const TextStyle(fontWeight: FontWeight.w600)),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(activeTrackColor: kDark, inactiveTrackColor: kMint, thumbColor: Colors.white, overlayColor: Colors.transparent),
                child: Slider(value: f.maxKm, min: 0, max: 25, divisions: 25, onChanged: (v) => setState(() => f.maxKm = v)),
              ),
            ],
            const SizedBox(height: 14),
            _label('Amenities'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in amen.entries)
                FilterChip(
                  avatar: Icon(e.value, size: 16, color: kDark),
                  label: Text(e.key),
                  selected: f.amenities.contains(e.key),
                  selectedColor: kMintBg,
                  checkmarkColor: kTeal,
                  onSelected: (v) => setState(() => v ? f.amenities.add(e.key) : f.amenities.remove(e.key)),
                ),
            ]),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
          child: SafeArea(top: false, child: PrimaryButton('Show $count Results', arrow: false, onTap: () => Navigator.pop(context, f))),
        ),
      ]),
    );
  }

  Widget _label(String t) => Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)));
}
