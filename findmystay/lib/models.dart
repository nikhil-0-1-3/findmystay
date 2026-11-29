import 'dart:math' as math;

String _s(dynamic v) => v?.toString() ?? '';
int _i(dynamic v) => (v as num?)?.toInt() ?? 0;
DateTime? _date(dynamic value) {
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

class Pos {
  final double lat, lng;
  const Pos(this.lat, this.lng);
}

/// Haversine distance in km.
double kmBetween(Pos a, Pos b) {
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(b.lat - a.lat), dLng = rad(b.lng - a.lng);
  final h = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(a.lat)) * math.cos(rad(b.lat)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * 6371.0 * math.asin(math.sqrt(h));
}

class Property {
  final String id, ownerId, ownerName, title, type, gender, furnishing, address, locality, city, description;
  final int rent, deposit, reviewCount;
  final double rating;
  final List<String> photos, amenities;
  final Map<String, int> rooms;
  final bool verified, active;
  final DateTime? availableFrom;
  final double? lat, lng;
  final String contactPhone;
  final bool managed; // PG/hostel data managed by the FindMyStay admin team
  Property({
    required this.id, required this.ownerId, required this.ownerName, required this.title,
    required this.type, required this.gender, required this.furnishing, required this.address,
    required this.locality, required this.city, required this.description, required this.rent,
    required this.deposit, required this.reviewCount, required this.rating, required this.photos,
    required this.amenities, required this.rooms, required this.verified, required this.active,
    this.availableFrom, this.lat, this.lng, this.contactPhone = '', this.managed = false,
  });
  factory Property.fromMap(String id, Map<String, dynamic> m) {
    return Property(
      id: id, ownerId: _s(m['ownerId']), ownerName: _s(m['ownerName']), title: _s(m['title']),
      type: _s(m['type']), gender: _s(m['gender']).isEmpty ? 'Any' : _s(m['gender']),
      furnishing: _s(m['furnishing']), address: _s(m['address']), locality: _s(m['locality']),
      city: _s(m['city']), description: _s(m['description']), rent: _i(m['rent']),
      deposit: _i(m['deposit']), reviewCount: _i(m['reviewCount']),
      rating: (m['rating'] as num?)?.toDouble() ?? 0,
      photos: List<String>.from(m['photos'] ?? const []),
      amenities: List<String>.from(m['amenities'] ?? const []),
      rooms: ((m['rooms'] as Map?) ?? {}).map((k, v) => MapEntry(k.toString(), _i(v))),
      verified: m['verified'] == true, active: m['active'] != false,
      availableFrom: _date(m['availableFrom']),
      lat: (m['lat'] as num?)?.toDouble(), lng: (m['lng'] as num?)?.toDouble(),
      contactPhone: _s(m['contactPhone']), managed: m['managed'] == true,
    );
  }

  double? distanceFrom(Pos? p) => (p == null || lat == null || lng == null) ? null : kmBetween(p, Pos(lat!, lng!));
}

class AppUser {
  final String uid, name, email, photoUrl, role, occupation, area, city, moveIn, phone, bio;
  final int age, budgetMin, budgetMax;
  final List<String> interests;
  final bool lookingForFlatmate, verified;
  AppUser({
    required this.uid, required this.name, required this.email, required this.photoUrl,
    required this.role, required this.occupation, required this.area, required this.city,
    required this.moveIn, required this.phone, required this.bio, required this.age,
    required this.budgetMin, required this.budgetMax, required this.interests,
    required this.lookingForFlatmate, required this.verified,
  });
  factory AppUser.fromMap(String uid, Map<String, dynamic> m) {
    return AppUser(
      uid: uid, name: _s(m['name']), email: _s(m['email']), photoUrl: _s(m['photoUrl']),
      role: _s(m['role']), occupation: _s(m['occupation']), area: _s(m['area']),
      city: _s(m['city']), moveIn: _s(m['moveIn']), phone: _s(m['phone']), bio: _s(m['bio']),
      age: _i(m['age']), budgetMin: _i(m['budgetMin']), budgetMax: _i(m['budgetMax']),
      interests: List<String>.from(m['interests'] ?? const []),
      lookingForFlatmate: m['lookingForFlatmate'] == true, verified: m['verified'] == true,
    );
  }

  /// Simple compatibility score (0-99) from shared interests, budget overlap and area.
  int matchWith(AppUser me) {
    var score = 50;
    final shared = interests.where(me.interests.contains).length;
    score += (shared * 8).clamp(0, 25);
    if (budgetMax > 0 && me.budgetMax > 0 && budgetMin <= me.budgetMax && me.budgetMin <= budgetMax) score += 15;
    if (area.isNotEmpty && area.toLowerCase() == me.area.toLowerCase()) score += 9;
    return score.clamp(0, 99);
  }
}

class Visit {
  final String id, propertyId, propertyTitle, ownerId, seekerId, seekerName, status;
  final DateTime when;
  Visit.fromMap(String id, Map<String, dynamic> data)
      : id = id,
        propertyId = _s(data['propertyId']),
        propertyTitle = _s(data['propertyTitle']),
        ownerId = _s(data['ownerId']),
        seekerId = _s(data['seekerId']),
        seekerName = _s(data['seekerName']),
        status = _s(data['status']),
        when = _date(data['when']) ?? DateTime.fromMillisecondsSinceEpoch(0);
}

class Filters {
  String query = '', type = 'Any', gender = 'Any', furnishing = 'Any', sort = 'Nearest';
  double minRent = 2000, maxRent = 50000, maxKm = 0; // maxKm 0 = any distance
  Set<String> amenities = {};
  Filters();
  Filters copy() => Filters()
    ..query = query ..type = type ..gender = gender ..furnishing = furnishing ..sort = sort
    ..minRent = minRent ..maxRent = maxRent ..maxKm = maxKm ..amenities = {...amenities};
  int get activeCount =>
      (type != 'Any' ? 1 : 0) + (gender != 'Any' ? 1 : 0) + (furnishing != 'Any' ? 1 : 0) +
      (minRent > 2000 || maxRent < 50000 ? 1 : 0) + (maxKm > 0 ? 1 : 0) + (amenities.isNotEmpty ? 1 : 0);

  bool matches(Property p, [Pos? pos]) {
    final q = query.trim().toLowerCase();
    if (q.isNotEmpty && !('${p.title} ${p.locality} ${p.address}'.toLowerCase().contains(q))) return false;
    if (type != 'Any' && p.type != type) return false;
    if (gender != 'Any' && p.gender != 'Any' && p.gender != gender) return false;
    if (furnishing != 'Any' && p.furnishing != furnishing) return false;
    if (p.rent < minRent || p.rent > maxRent) return false;
    if (maxKm > 0 && pos != null) {
      final d = p.distanceFrom(pos);
      if (d != null && d > maxKm) return false;
    }
    return amenities.every(p.amenities.contains);
  }
}

/// "I have a room, need a roommate" (have_room) or "I need a room / roommate" (need_room).
class RoommatePost {
  final String id, ownerId, ownerName, ownerPhoto, kind, title, description, city, locality, address, gender, occupation;
  final int rent;
  final List<String> roomPhotos, selfPhotos;
  final double? lat, lng;
  final bool active;
  final DateTime? moveIn, createdAt;
  RoommatePost({
    required this.id, required this.ownerId, required this.ownerName, required this.ownerPhoto,
    required this.kind, required this.title, required this.description, required this.city,
    required this.locality, required this.address, required this.gender, required this.occupation,
    required this.rent, required this.roomPhotos, required this.selfPhotos, required this.active,
    this.lat, this.lng, this.moveIn, this.createdAt,
  });
  bool get haveRoom => kind == 'have_room';
  List<String> get allPhotos => [...roomPhotos, ...selfPhotos];
  factory RoommatePost.fromMap(String id, Map<String, dynamic> m) {
    return RoommatePost(
      id: id, ownerId: _s(m['ownerId']), ownerName: _s(m['ownerName']), ownerPhoto: _s(m['ownerPhoto']),
      kind: _s(m['kind']), title: _s(m['title']), description: _s(m['description']), city: _s(m['city']),
      locality: _s(m['locality']), address: _s(m['address']),
      gender: _s(m['gender']).isEmpty ? 'Any' : _s(m['gender']),
      occupation: _s(m['occupation']).isEmpty ? 'Any' : _s(m['occupation']),
      rent: _i(m['rent']), roomPhotos: List<String>.from(m['roomPhotos'] ?? const []),
      selfPhotos: List<String>.from(m['selfPhotos'] ?? const []), active: m['active'] != false,
      lat: (m['lat'] as num?)?.toDouble(), lng: (m['lng'] as num?)?.toDouble(),
      moveIn: _date(m['moveIn']), createdAt: _date(m['createdAt']),
    );
  }
}
