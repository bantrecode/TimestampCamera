/// One row of the device log (a scanned label plus where and when it was shot).
class DeviceEntry {
  const DeviceEntry({
    required this.takenAt,
    this.serial = '',
    this.mac = '',
    this.model = '',
    this.note = '',
    this.latitude,
    this.longitude,
    this.address = '',
    this.photoName = '',
    this.photoPath = '',
    this.photoWidth = 0,
    this.photoHeight = 0,
    this.aiPending = false,
  });

  factory DeviceEntry.fromJson(Map<String, dynamic> j) => DeviceEntry(
    takenAt:
        DateTime.tryParse((j['takenAt'] as String?) ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0),
    serial: (j['serial'] as String?) ?? '',
    mac: (j['mac'] as String?) ?? '',
    model: (j['model'] as String?) ?? '',
    note: (j['note'] as String?) ?? '',
    latitude: (j['latitude'] as num?)?.toDouble(),
    longitude: (j['longitude'] as num?)?.toDouble(),
    address: (j['address'] as String?) ?? '',
    photoName: (j['photoName'] as String?) ?? '',
    photoPath: (j['photoPath'] as String?) ?? '',
    photoWidth: (j['photoWidth'] as num?)?.toInt() ?? 0,
    photoHeight: (j['photoHeight'] as num?)?.toInt() ?? 0,
    aiPending: (j['aiPending'] as bool?) ?? false,
  );

  final DateTime takenAt;
  final String serial;
  final String mac;
  final String model;
  final String note;
  final double? latitude;
  final double? longitude;
  final String address;
  final String photoName;

  /// Photo the fields were read from, kept so AI can re-check it once online.
  final String photoPath;
  final int photoWidth;
  final int photoHeight;

  /// Saved from on-device OCR while offline; AI has not confirmed it yet.
  final bool aiPending;

  DeviceEntry copyWith({String? serial, String? mac, String? model, bool? aiPending}) => DeviceEntry(
    takenAt: takenAt,
    serial: serial ?? this.serial,
    mac: mac ?? this.mac,
    model: model ?? this.model,
    note: note,
    latitude: latitude,
    longitude: longitude,
    address: address,
    photoName: photoName,
    photoPath: photoPath,
    photoWidth: photoWidth,
    photoHeight: photoHeight,
    aiPending: aiPending ?? this.aiPending,
  );

  Map<String, dynamic> toJson() => {
    'takenAt': takenAt.toIso8601String(),
    'serial': serial,
    'mac': mac,
    'model': model,
    'note': note,
    'latitude': latitude,
    'longitude': longitude,
    'address': address,
    'photoName': photoName,
    'photoPath': photoPath,
    'photoWidth': photoWidth,
    'photoHeight': photoHeight,
    'aiPending': aiPending,
  };
}
