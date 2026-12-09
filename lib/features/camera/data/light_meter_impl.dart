import 'dart:io';
import 'dart:typed_data';

import 'package:exif/exif.dart';

import '../../../core/constants/quality_thresholds.dart';
import '../domain/repositories/support_repositories.dart';

/// Judges low light from the EXIF exposure time and ISO of a captured frame.
class LightMeterImpl implements LightMeter {
  @override
  Future<bool> isLowLight(String path) async {
    try {
      final raf = await File(path).open();
      final Uint8List head;
      try {
        head = await raf.read(256 * 1024);
      } finally {
        await raf.close();
      }
      final tags = await readExifFromBytes(head);
      final iso = int.tryParse(tags['EXIF ISOSpeedRatings']?.printable ?? '');
      final exposure = tags['EXIF ExposureTime']?.values;
      double? seconds;
      if (exposure is IfdRatios && exposure.ratios.isNotEmpty) {
        final r = exposure.ratios.first;
        seconds = r.denominator == 0 ? null : r.numerator / r.denominator;
      }
      if (seconds != null && seconds > QualityThresholds.lowLightExposureSeconds) return true;
      if (iso != null && iso >= QualityThresholds.lowLightIso) return true;
      return false;
    } catch (_) {
      return false;
    }
  }
}
