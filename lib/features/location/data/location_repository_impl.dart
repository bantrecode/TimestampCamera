import 'dart:async';
import 'dart:math' as math;

import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../domain/entities/location_info.dart';
import '../domain/repositories/location_repository.dart';

class LocationRepositoryImpl implements LocationRepository {
  LocationInfo? _cached;

  @override
  LocationInfo? get cached => _cached;

  LocationInfo _map(Position p) => LocationInfo(
        latitude: p.latitude,
        longitude: p.longitude,
        accuracyMeters: p.accuracy,
        altitude: p.altitude,
        speedMps: p.speed >= 0 ? p.speed : null,
        isMock: p.isMocked,
        timestamp: p.timestamp,
      );

  Future<LocationStatus> _checkAccess() async {
    if (!await Geolocator.isLocationServiceEnabled()) return LocationStatus.serviceDisabled;
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) return LocationStatus.permissionDenied;
    if (perm == LocationPermission.deniedForever) return LocationStatus.permissionDenied;
    return LocationStatus.ok;
  }

  @override
  Future<LocationResult> current({Duration timeout = const Duration(seconds: 3)}) async {
    try {
      final access = await _checkAccess();
      if (access != LocationStatus.ok) return LocationResult(access, _cached);
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(accuracy: LocationAccuracy.best, timeLimit: timeout),
      );
      _cached = _map(pos);
      return LocationResult(LocationStatus.ok, _cached);
    } catch (_) {
      // No signal in time: fall back to the last known fix, if any.
      final last = _cached ?? await _lastKnown();
      return LocationResult(last == null ? LocationStatus.unavailable : LocationStatus.ok, last);
    }
  }

  Future<LocationInfo?> _lastKnown() async {
    try {
      final p = await Geolocator.getLastKnownPosition();
      if (p == null) return null;
      _cached = _map(p);
      return _cached;
    } catch (_) {
      return null;
    }
  }

  @override
  Stream<LocationResult> watch() async* {
    final access = await _checkAccess();
    if (access != LocationStatus.ok) {
      yield LocationResult(access, _cached);
      return;
    }
    yield* Geolocator.getPositionStream(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.best, distanceFilter: 3),
    ).map((p) {
      _cached = _map(p);
      return LocationResult(LocationStatus.ok, _cached);
    }).handleError((Object _) {});
  }
}

/// Reverse geocoding with a coordinate-rounded cache. Offline => null.
class AddressRepositoryImpl implements AddressRepository {
  final _cache = <String, String?>{};
  final _geocoding = Geocoding();

  @override
  Future<String?> addressFor(double latitude, double longitude) async {
    // ~110 m buckets (3 decimals) so nearby shots reuse the lookup.
    final key = '${latitude.toStringAsFixed(3)},${longitude.toStringAsFixed(3)}';
    if (_cache.containsKey(key)) return _cache[key];
    try {
      final marks = await _geocoding.placemarkFromCoordinates(latitude, longitude).timeout(const Duration(seconds: 3));
      if (marks.isEmpty) return null;
      final m = marks.first;
      final parts = <String?>[m.street, m.subAdministrativeArea ?? m.subLocality, m.administrativeArea, m.country]
          .whereType<String>()
          .where((s) => s.trim().isNotEmpty)
          .toList();
      final text = parts.isEmpty ? null : parts.join(', ');
      _cache[key] = text;
      return text;
    } catch (_) {
      return null; // offline or geocoder unavailable: caller shows coordinates only
    }
  }
}

/// Tilt-compensated compass heading of the back camera direction.
class HeadingRepositoryImpl implements HeadingRepository {
  @override
  Stream<double> get headings {
    late StreamController<double> controller;
    StreamSubscription<AccelerometerEvent>? aSub;
    StreamSubscription<MagnetometerEvent>? mSub;
    AccelerometerEvent? a;
    double? last;
    controller = StreamController<double>.broadcast(
      onListen: () {
        const period = Duration(milliseconds: 200);
        aSub = accelerometerEventStream(samplingPeriod: period).listen((e) => a = e, onError: (_) {});
        mSub = magnetometerEventStream(samplingPeriod: period).listen((m) {
          final g = a;
          if (g == null) return;
          final h = _heading(g, m);
          if (h == null) return;
          // Low-pass to avoid jitter.
          last = last == null ? h : _blend(last!, h, 0.25);
          controller.add(last!);
        }, onError: (_) {});
      },
      onCancel: () async {
        await aSub?.cancel();
        await mSub?.cancel();
      },
    );
    return controller.stream;
  }

  static double _blend(double from, double to, double k) {
    var d = ((to - from + 540) % 360) - 180;
    return (from + d * k + 360) % 360;
  }

  /// Azimuth of the device -Z axis (back camera) using gravity + magnetic field.
  static double? _heading(AccelerometerEvent a, MagnetometerEvent m) {
    final ax = a.x, ay = a.y, az = a.z;
    // East = m x a
    var ex = m.y * az - m.z * ay;
    var ey = m.z * ax - m.x * az;
    var ez = m.x * ay - m.y * ax;
    final en = math.sqrt(ex * ex + ey * ey + ez * ez);
    if (en < 1e-3) return null;
    ex /= en; ey /= en; ez /= en;
    final an = math.sqrt(ax * ax + ay * ay + az * az);
    if (an < 1e-3) return null;
    final ux = ax / an, uy = ay / an;
    // North = up x east
    final nz = ux * ey - uy * ex;
    // Camera direction d = (0,0,-1): east comp = -ez, north comp = -nz.
    final deg = math.atan2(-ez, -nz) * 180 / math.pi;
    return (deg + 360) % 360;
  }
}
