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
  });

  factory DeviceEntry.fromJson(Map<String, dynamic> j) => DeviceEntry(
        takenAt: DateTime.tryParse((j['takenAt'] as String?) ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
        serial: (j['serial'] as String?) ?? '',
        mac: (j['mac'] as String?) ?? '',
        model: (j['model'] as String?) ?? '',
        note: (j['note'] as String?) ?? '',
        latitude: (j['latitude'] as num?)?.toDouble(),
        longitude: (j['longitude'] as num?)?.toDouble(),
        address: (j['address'] as String?) ?? '',
        photoName: (j['photoName'] as String?) ?? '',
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
      };
}
