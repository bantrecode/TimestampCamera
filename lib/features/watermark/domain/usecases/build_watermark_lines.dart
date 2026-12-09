import '../../../../core/utils/date_formats.dart';
import '../../../location/domain/entities/location_info.dart';
import '../entities/watermark_config.dart';

/// Inputs for the watermark text, gathered at the moment of capture.
class WatermarkData {
  const WatermarkData({
    required this.time,
    this.location,
    this.address,
    this.headingDegrees,
    this.index = 0,
    this.noLocationText = 'No location',
    this.locale,
  });

  /// Capture instant.
  final DateTime time;
  final LocationInfo? location;
  final String? address;
  final double? headingDegrees;
  final int index;
  final String noLocationText;
  final String? locale;
}

/// Pure text composition shared by the live overlay and the native renderer.
abstract final class BuildWatermarkLines {
  static const _compass = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];

  /// Time shifted to the configured offset (or the device zone).
  static DateTime zoned(DateTime instant, WatermarkConfig config) {
    final utc = instant.toUtc();
    final offset = config.utcOffsetMinutes;
    return offset == null ? instant.toLocal() : utc.add(Duration(minutes: offset));
  }

  static String timezoneLabel(DateTime instant, WatermarkConfig config) {
    final minutes = config.utcOffsetMinutes ?? instant.toLocal().timeZoneOffset.inMinutes;
    final sign = minutes < 0 ? '-' : '+';
    final abs = minutes.abs();
    final h = (abs ~/ 60).toString().padLeft(2, '0');
    final m = (abs % 60).toString().padLeft(2, '0');
    return 'UTC$sign$h:$m';
  }

  static String compassLabel(double degrees) {
    final d = ((degrees % 360) + 360) % 360;
    final idx = ((d + 22.5) ~/ 45) % 8;
    return '${_compass[idx]} ${d.round()}°';
  }

  static List<String> build(WatermarkConfig config, WatermarkData data) {
    final lines = <String>[];
    for (final field in config.fields) {
      switch (field) {
        case WatermarkField.dateTime:
          lines.add(WatermarkDateFormats.format(zoned(data.time, config), config.dateFormatId, locale: data.locale));
        case WatermarkField.timezone:
          lines.add(timezoneLabel(data.time, config));
        case WatermarkField.coordinates:
          final loc = data.location;
          if (loc == null) {
            lines.add(data.noLocationText);
          } else {
            final acc = loc.accuracyMeters == null ? '' : ' (±${loc.accuracyMeters!.round()} m)';
            lines.add('${loc.latitude.toStringAsFixed(6)}, ${loc.longitude.toStringAsFixed(6)}$acc');
          }
        case WatermarkField.address:
          final a = data.address;
          if (a != null && a.trim().isNotEmpty) lines.add(a.trim());
        case WatermarkField.altitude:
          final alt = data.location?.altitude;
          if (alt != null) lines.add('${alt.round()} m');
        case WatermarkField.speed:
          final s = data.location?.speedMps;
          if (s != null) lines.add('${(s * 3.6).toStringAsFixed(1)} km/h');
        case WatermarkField.photoIndex:
          if (data.index > 0) lines.add('#${data.index.toString().padLeft(4, '0')}');
        case WatermarkField.compass:
          final h = data.headingDegrees;
          if (h != null) lines.add(compassLabel(h));
        case WatermarkField.note:
          if (config.note.trim().isNotEmpty) lines.add(config.note.trim());
        case WatermarkField.project:
          if (config.projectName.trim().isNotEmpty) lines.add(config.projectName.trim());
        case WatermarkField.author:
          if (config.authorName.trim().isNotEmpty) lines.add(config.authorName.trim());
      }
    }
    return lines;
  }
}
