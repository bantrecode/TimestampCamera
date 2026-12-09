import '../entities/location_info.dart';

abstract class LocationRepository {
  /// High-accuracy fix, falling back to the cached last fix. Never throws.
  Future<LocationResult> current({Duration timeout});

  /// Last known fix without waiting.
  LocationInfo? get cached;

  /// Continuous updates for the live overlay.
  Stream<LocationResult> watch();
}

abstract class AddressRepository {
  /// Human-readable address, or null when offline / unknown.
  Future<String?> addressFor(double latitude, double longitude);
}

abstract class HeadingRepository {
  /// Compass heading in degrees (0..360), or null when unavailable.
  Stream<double> get headings;
}
