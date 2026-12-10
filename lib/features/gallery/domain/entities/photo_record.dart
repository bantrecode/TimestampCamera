/// Metadata of one saved photo or video (the file lives in app storage).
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
    this.isVideo = false,
    this.durationMs = 0,
    this.thumbPath,
    this.sha256,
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

  /// True for a recorded video; [path] then points to an .mp4.
  final bool isVideo;
  final int durationMs;

  /// Small JPEG still used as the grid thumbnail of a video.
  final String? thumbPath;

  /// SHA-256 (hex) of the unstamped capture, proof the pixels were not edited.
  final String? sha256;

  PhotoRecord copyWith({int? id, String? path}) => PhotoRecord(
        id: id ?? this.id,
        path: path ?? this.path,
        originalPath: originalPath,
        takenAt: takenAt,
        latitude: latitude,
        longitude: longitude,
        accuracyMeters: accuracyMeters,
        address: address,
        isMockLocation: isMockLocation,
        width: width,
        height: height,
        sizeBytes: sizeBytes,
        sharpness: sharpness,
        note: note,
        isVideo: isVideo,
        durationMs: durationMs,
        thumbPath: thumbPath,
        sha256: sha256,
      );
}
