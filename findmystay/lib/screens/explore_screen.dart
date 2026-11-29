import 'package:flutter/material.dart';
import '../location.dart';
import '../models.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets.dart';
import 'filters_screen.dart';
import 'property_details_screen.dart';

class ExploreScreen extends StatefulWidget {
  final bool standalone;
  final String type, query;
  const ExploreScreen({super.key, this.standalone = false, this.type = 'Any', this.query = ''});
  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  late final Filters f = Filters()..type = widget.type..query = widget.query;
  late final q = TextEditingController(text: widget.query);
  List<Property> all = [];
  int limit = 40;
  static const sorts = ['Nearest', 'Newest', 'Price ↑', 'Price ↓', 'Top rated'];

  void _r() { if (mounted) setState(() {}); }
  @override
  void initState() { super.initState(); userPos.addListener(_r); }
  @override
  void dispose() { userPos.removeListener(_r); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 14, 4),
              child: Row(children: [
                if (widget.standalone)
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back))
                else
                  const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: q,
                    onChanged: (v) => setState(() => f.query = v),
                    decoration: InputDecoration(
                      hintText: 'Search locality, college or office...', prefixIcon: const Icon(Icons.search, color: kGrey),
                      filled: true, fillColor: kField, contentPadding: EdgeInsets.zero,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Badge(
                  isLabelVisible: f.activeCount > 0,
                  label: Text('${f.activeCount}'),
                  child: IconButton(
                    icon: const Icon(Icons.tune),
                    onPressed: () async {
                      final r = await Navigator.push<Filters>(
                          context, MaterialPageRoute(builder: (_) => FiltersScreen(initial: f.copy(), all: all)));
                      if (r != null) {
                        setState(() {
                          f.type = r.type; f.gender = r.gender; f.furnishing = r.furnishing;
                          f.minRent = r.minRent; f.maxRent = r.maxRent; f.amenities = r.amenities; f.maxKm = r.maxKm;
                        });
                      }
                    },
                  ),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 10, 0),
              child: Row(children: [
                if (userPos.value == null)
                  TextButton.icon(onPressed: () => useMyLocation(context), icon: const Icon(Icons.my_location, size: 16), label: const Text('Use my location'))
                else
                  const Row(children: [Icon(Icons.my_location, size: 14, color: kTeal), SizedBox(width: 4), Text('Near you', style: TextStyle(fontSize: 12, color: kTeal, fontWeight: FontWeight.w600))]),
                const Spacer(),
                PopupMenuButton<String>(
                  onSelected: (v) => setState(() => f.sort = v),
                  itemBuilder: (_) => [for (final s in sorts) PopupMenuItem(value: s, child: Text(s))],
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Row(children: [const Icon(Icons.swap_vert, size: 18), const SizedBox(width: 4), Text(f.sort, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))]),
                  ),
                ),
              ]),
            ),
            Expanded(
              child: ValueListenableBuilder<String>(
                valueListenable: cityNotifier,
                builder: (_, city, __) => StreamBuilder<List<Property>>(
                  stream: Svc.properties(city, limit: limit),
                  builder: (c, s) {
                    if (s.hasError) return const EmptyState(Icons.cloud_off, 'Could not load listings.\nCheck your connection.');
                    if (!s.hasData) return const Center(child: CircularProgressIndicator(color: kTeal));
                    all = s.data!;
                    final l = sortProps(all.where((p) => f.matches(p, userPos.value)).toList(), f.sort, userPos.value);
                    if (l.isEmpty) return EmptyState(Icons.search_off, 'No properties match in $city.\nTry changing your filters.');
                    return ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 16), children: [
                      Padding(padding: const EdgeInsets.only(bottom: 10), child: Text('${l.length} stays in $city', style: const TextStyle(color: kGrey))),
                      for (final p in l)
                        PropertyCard(p, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PropertyDetailsScreen(id: p.id)))),
                      if (all.length >= limit)
                        TextButton(onPressed: () => setState(() => limit += 40), child: const Text('Load more')),
                    ]);
                  },
                ),
              ),
            ),
          ]),
        ),
      );
}
