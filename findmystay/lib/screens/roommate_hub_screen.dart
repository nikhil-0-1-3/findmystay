import 'package:flutter/material.dart';
import '../location.dart';
import '../models.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets.dart';
import 'property_details_screen.dart';

class RoommateHubScreen extends StatelessWidget {
  const RoommateHubScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Find a Roommate',
                    style:
                        TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              ),
            ),
            Expanded(
              child: ValueListenableBuilder<String>(
                valueListenable: cityNotifier,
                builder: (_, city, __) => StreamBuilder<List<Property>>(
                  stream: Svc.properties(city, limit: 40),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const EmptyState(Icons.cloud_off,
                          'Could not load flats.\nCheck your connection.');
                    }
                    if (!snapshot.hasData) {
                      return const Center(
                          child: CircularProgressIndicator(color: kTeal));
                    }

                    final listings = sortProps(
                      snapshot.data!.where((property) {
                        if (!property.active ||
                            property.type != 'Flat' ||
                            property.managed) {
                          return false;
                        }
                        if (property.ownerId.isEmpty ||
                            (!Svc.isGuest && property.ownerId == Svc.uid)) {
                          return false;
                        }
                        return !Svc.blocked.value.contains(property.ownerId);
                      }).toList(),
                      'Nearest',
                      userPos.value,
                    );

                    if (listings.isEmpty) {
                      return EmptyState(
                        Icons.apartment_outlined,
                        'No flats uploaded by other users in $city yet.',
                      );
                    }

                    return ListView(
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
                      children: [
                        for (final property in listings)
                          PropertyCard(
                            property,
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    PropertyDetailsScreen(id: property.id),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ]),
        ),
      );
}
