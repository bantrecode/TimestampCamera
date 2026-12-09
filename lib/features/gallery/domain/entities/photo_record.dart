/// Metadata of one saved photo (the image file lives in app storage).
class PhotoRecord {
  const PhotoRecord({
    this.id,
    required this.path,
    this.originalPath,
    required this.takenAt,
    this.latitude,
    this.longitude,
    this.accuracyMeters,
    this.address,
    this.isMockLocation = false,
    this.width = 0,
    this.height = 0,
    this.sizeBytes = 0,
    this.sharpness,
    this.note = '',
  });

  final int? id;
  final String path;
  final String? originalPath;
  final DateTime takenAt;
  final double? latitude;
  final double? longitude;
  final double? accuracyMeters;
  final String? address;
  final bool isMockLocation;
  final int width;
  final int height;
  final int sizeBytes;
  final double? sharpness;
  final String note;
}
