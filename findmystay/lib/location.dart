import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'models.dart';
import 'services.dart';

/// Last known device position (null until the user allows location).
final userPos = ValueNotifier<Pos?>(null);

const cityCenters = <String, Pos>{
  'Delhi NCR': Pos(28.6139, 77.2090),
  'Mumbai': Pos(19.0760, 72.8777),
  'Bengaluru': Pos(12.9716, 77.5946),
  'Pune': Pos(18.5204, 73.8567),
  'Hyderabad': Pos(17.3850, 78.4867),
  'Chennai': Pos(13.0827, 80.2707),
  'Kolkata': Pos(22.5726, 88.3639),
  'Jaipur': Pos(26.9124, 75.7873),
};

/// Closest supported city within 80 km (Noida / Gurgaon / Ghaziabad fall under Delhi NCR).
String? nearestCity(Pos p) {
  String? best;
  var bd = 80.0;
  cityCenters.forEach((c, pos) {
    final d = kmBetween(p, pos);
    if (d < bd) { bd = d; best = c; }
  });
  return best;
}

enum LocResult { ok, denied, deniedForever, serviceOff, error }

StreamSubscription<Position>? _tracking;
bool _autoCity = true; // false once the user picks a city by hand

void chooseCity(String city) {
  _autoCity = false;
  cityNotifier.value = city;
}

void _apply(Position p) {
  final pos = Pos(p.latitude, p.longitude);
  userPos.value = pos;
  if (_autoCity) {
    final c = nearestCity(pos);
    if (c != null) cityNotifier.value = c;
  }
}

/// Keeps [userPos] up to date while the app is running.
void _startTracking() {
  _tracking ??= Geolocator.getPositionStream(
    locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 100),
  ).listen(_apply, onError: (_) {
    _tracking?.cancel();
    _tracking = null;
  });
}

Future<LocResult> locate({bool setCity = true}) async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return LocResult.serviceOff;
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied) return LocResult.denied;
    if (perm == LocationPermission.deniedForever) return LocResult.deniedForever;
    Position p;
    try {
      p = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)));
    } catch (_) {
      // weak GPS (indoors): fall back to the last fix instead of failing
      final last = kIsWeb ? null : await Geolocator.getLastKnownPosition();
      if (last == null) rethrow;
      p = last;
    }
    if (setCity) {
      _autoCity = true;
      _apply(p);
    } else {
      userPos.value = Pos(p.latitude, p.longitude);
    }
    _startTracking();
    return LocResult.ok;
  } catch (_) {
    return LocResult.error;
  }
}

Future<Placemark?> reverseGeocode(Pos p) async {
  try {
    final l = await placemarkFromCoordinates(p.lat, p.lng);
    return l.isEmpty ? null : l.first;
  } catch (_) {
    return null;
  }
}

Future<Pos?> forwardGeocode(String address) async {
  try {
    final l = await locationFromAddress(address);
    return l.isEmpty ? null : Pos(l.first.latitude, l.first.longitude);
  } catch (_) {
    return null;
  }
}

List<Property> sortProps(List<Property> l, String sort, Pos? pos) {
  final r = [...l];
  double d(Property p) => p.distanceFrom(pos) ?? double.infinity;
  if (sort == 'Price ↑') {
    r.sort((a, b) => a.rent.compareTo(b.rent));
  } else if (sort == 'Price ↓') {
    r.sort((a, b) => b.rent.compareTo(a.rent));
  } else if (sort == 'Nearest' && pos != null) {
    r.sort((a, b) => d(a).compareTo(d(b)));
  } else if (sort == 'Top rated') {
    r.sort((a, b) => b.rating.compareTo(a.rating));
  }
  return r;
}
