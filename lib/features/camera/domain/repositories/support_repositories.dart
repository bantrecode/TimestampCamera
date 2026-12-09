/// Device steadiness from gyroscope/accelerometer.
abstract class StabilityRepository {
  /// Current averaged motion level (lower is steadier).
  Stream<double> get motion;
  bool get isSteady;

  /// Completes true when steady, false if [maxWait] elapsed first.
  Future<bool> waitUntilSteady(Duration maxWait);
}

/// Reads exposure metadata from a captured file to judge light level.
abstract class LightMeter {
  Future<bool> isLowLight(String path);
}

/// App-private file locations.
abstract class PhotoStorage {
  Future<String> newPhotoPath({String suffix = '', String ext = 'jpg'});

  /// Unique path inside photo storage for a human-readable [baseName].
  Future<String> pathForName(String baseName, {String ext = 'jpg'});

  /// Renames a stored file; returns the new path.
  Future<String> rename(String path, String newBaseName);
  Future<void> deleteFile(String path);
  Future<void> copyFile(String from, String to);
}
