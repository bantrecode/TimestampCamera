import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timestamp_camera/core/utils/date_formats.dart';
import 'package:timestamp_camera/features/location/domain/entities/location_info.dart';
import 'package:timestamp_camera/features/settings/domain/entities/app_settings.dart';
import 'package:timestamp_camera/features/watermark/domain/entities/watermark_config.dart';
import 'package:timestamp_camera/features/watermark/domain/entities/watermark_templates.dart';
import 'package:timestamp_camera/features/watermark/domain/usecases/build_watermark_lines.dart';

void main() {
  setUpAll(initializeDateFormatting);
  final t = DateTime(2026, 3, 7, 15, 4, 9);

  group('date formats', () {
    test('offers at least 6 patterns', () => expect(WatermarkDateFormats.options.length, greaterThanOrEqualTo(6)));

    test('formats each pattern', () {
      expect(WatermarkDateFormats.format(t, 'dmy24', locale: 'en'), '07/03/2026 15:04:09');
      expect(WatermarkDateFormats.format(t, 'iso24', locale: 'en'), '2026-03-07 15:04');
      expect(WatermarkDateFormats.format(t, 'dmy12', locale: 'en'), '07/03/2026 03:04:09 PM');
      expect(WatermarkDateFormats.format(t, 'weekday', locale: 'en'), 'Saturday, 07/03/2026 15:04');
      expect(WatermarkDateFormats.format(t, 'long', locale: 'en'), '7 March 2026 15:04');
      expect(WatermarkDateFormats.format(t, 'us12', locale: 'en'), '03/07/2026 03:04 PM');
    });

    test('unknown id falls back to the first format', () {
      expect(WatermarkDateFormats.format(t, 'nope', locale: 'en'), '07/03/2026 15:04:09');
    });
  });

  group('WatermarkConfig JSON', () {
    test('round-trips', () {
      final c = WatermarkTemplates.apply('construction', const WatermarkConfig(note: 'Pile 4', authorName: 'An'));
      final back = WatermarkConfig.fromJson(jsonDecode(jsonEncode(c.toJson())) as Map<String, dynamic>);
      expect(back, c);
      expect(back.note, 'Pile 4');
    });

    test('tolerates garbage and missing keys', () {
      final c = WatermarkConfig.fromJson({'fields': ['dateTime', 'bogus'], 'position': 'nowhere', 'fontScale': 9});
      expect(c.fields, [WatermarkField.dateTime]);
      expect(c.position, WatermarkPosition.bottomLeft);
      expect(c.fontScale, 0.08); // clamped
    });

    test('eight templates exist and differ', () {
      expect(WatermarkTemplates.ids.length, 8);
      final fieldSets = WatermarkTemplates.ids.map((id) => WatermarkTemplates.apply(id, const WatermarkConfig()).fields.join(',')).toSet();
      expect(fieldSets.length, 8);
    });
  });

  group('BuildWatermarkLines', () {
    const loc = LocationInfo(latitude: 10.7769, longitude: 106.7009, accuracyMeters: 8.4, altitude: 12.3);

    test('full data produces ordered lines', () {
      final lines = BuildWatermarkLines.build(
        const WatermarkConfig(
          fields: [WatermarkField.dateTime, WatermarkField.coordinates, WatermarkField.altitude, WatermarkField.compass, WatermarkField.note],
          note: 'Hello',
          utcOffsetMinutes: 420,
        ),
        WatermarkData(time: DateTime.utc(2026, 3, 7, 8, 4, 9), location: loc, headingDegrees: 47, locale: 'en'),
      );
      expect(lines, ['07/03/2026 15:04:09', '10.776900, 106.700900 (±8 m)', '12 m', 'NE 47°', 'Hello']);
    });

    test('no location shows the fallback text and skips address/altitude', () {
      final lines = BuildWatermarkLines.build(
        const WatermarkConfig(fields: [WatermarkField.coordinates, WatermarkField.address, WatermarkField.altitude]),
        WatermarkData(time: t, noLocationText: 'No location'),
      );
      expect(lines, ['No location']);
    });

    test('timezone label and compass wrap', () {
      expect(BuildWatermarkLines.timezoneLabel(t, const WatermarkConfig(utcOffsetMinutes: -330)), 'UTC-05:30');
      expect(BuildWatermarkLines.compassLabel(359), 'N 359°');
      expect(BuildWatermarkLines.compassLabel(-90), 'W 270°');
    });

    test('blank optional texts are skipped', () {
      final lines = BuildWatermarkLines.build(
        const WatermarkConfig(fields: [WatermarkField.note, WatermarkField.project, WatermarkField.author], note: '  '),
        WatermarkData(time: t),
      );
      expect(lines, isEmpty);
    });
  });

  group('AppSettings JSON', () {
    test('round-trips and defaults on bad input', () {
      const s = AppSettings(quality: PhotoQuality.balanced, burst: BurstMode.on, saveOriginal: true, languageCode: 'vi');
      final back = AppSettings.fromJson(s.toJson());
      expect(back.quality, PhotoQuality.balanced);
      expect(back.burst, BurstMode.on);
      expect(back.languageCode, 'vi');
      expect(AppSettings.fromJson({'quality': 'zzz'}).quality, PhotoQuality.max);
    });
  });
}
