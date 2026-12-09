/// A GPS fix. All fields come from the device; nothing leaves the phone.
class LocationInfo {
  const LocationInfo({
    required this.latitude,
    required this.longitude,
    this.accuracyMeters,
    this.altitude,
    this.speedMps,
    this.isMock = false,
    this.timestamp,
  });

  final double latitude;
  final double longitude;
  final double? accuracyMeters;
  final double? altitude;

  /// Ground speed in metres per second, when the GPS reports it.
  final double? speedMps;

  /// True when Android reports a mock/fake provider. Recorded, not blocked.
  final bool isMock;
  final DateTime? timestamp;
}

enum LocationStatus { ok, permissionDenied, serviceDisabled, unavailable }

class LocationResult {
  const LocationResult(this.status, [this.info]);
  final LocationStatus status;
  final LocationInfo? info;
  bool get hasFix => info != null;
}
