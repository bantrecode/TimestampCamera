import 'package:flutter_test/flutter_test.dart';
import 'package:timestamp_camera/core/utils/file_names.dart';
import 'package:timestamp_camera/features/location/domain/entities/location_info.dart';
import 'package:timestamp_camera/features/settings/domain/entities/app_settings.dart';
import 'package:timestamp_camera/features/watermark/domain/entities/watermark_config.dart';
import 'package:timestamp_camera/features/watermark/domain/usecases/build_watermark_lines.dart';

void main() {
  final t = DateTime(2026, 12, 10, 8, 5, 3);

  group('FileNames', () {
    test('date-time mode', () {
      expect(FileNames.build(prefix: 'Site', mode: FileNameMode.dateTime, time: t, index: 7), 'Site_20261210_080503_007');
    });

    test('counter mode', () {
      expect(FileNames.build(prefix: 'TS', mode: FileNameMode.counter, time: t, index: 42), 'TS_0042');
    });

    test('prefix is sanitized', () {
      expect(AppSettings.sanitizePrefix('a b/c:d'), 'a_b_c_d');
      expect(AppSettings.sanitizePrefix(''), 'TS');
      expect(AppSettings.sanitizePrefix('x' * 40).length, 24);
    });

    test('user rename strips path separators and dots', () {
      expect(FileNames.sanitizeUserName(' my/photo?.jpg '), 'my_photo_.jpg');
      expect(FileNames.sanitizeUserName('...'), isNull);
      expect(FileNames.sanitizeUserName('   '), isNull);
    });
  });

  group('new watermark fields', () {
    test('speed converts m/s to km/h and index is padded', () {
      final lines = BuildWatermarkLines.build(
        const WatermarkConfig(fields: [WatermarkField.speed, WatermarkField.photoIndex]),
        WatermarkData(time: t, index: 12, location: const LocationInfo(latitude: 1, longitude: 2, speedMps: 10)),
      );
      expect(lines, ['36.0 km/h', '#0012']);
    });

    test('speed and index are skipped when unknown', () {
      final lines = BuildWatermarkLines.build(
        const WatermarkConfig(fields: [WatermarkField.speed, WatermarkField.photoIndex]),
        WatermarkData(time: t),
      );
      expect(lines, isEmpty);
    });

    test('font and margin survive JSON and are clamped', () {
      final c = WatermarkConfig.fromJson(const WatermarkConfig(font: WatermarkFont.mono, marginScale: 2).toJson());
      expect(c.font, WatermarkFont.mono);
      expect(c.marginScale, 2);
      final lg = WatermarkConfig.fromJson(const WatermarkConfig(logoPlacement: LogoPlacement.tiled, logoSize: 0.2, logoOpacity: 0.3).toJson());
      expect((lg.logoPlacement, lg.logoSize, lg.logoOpacity), (LogoPlacement.tiled, 0.2, 0.3));
      expect(WatermarkConfig.fromJson({'logoPlacement': 'nope', 'logoSize': 9}).logoSize, 0.8);
      expect(WatermarkConfig.fromJson({'marginScale': 99, 'font': 'nope'}).marginScale, 4);
      expect(WatermarkConfig.fromJson({'font': 'nope'}).font, WatermarkFont.sans);
    });
  });

  test('capture settings round-trip', () {
    final s = AppSettings.fromJson(const AppSettings(timerSeconds: 5, intervalSeconds: 30, touchToShoot: true, filePrefix: 'Job1').toJson());
    expect(s.timerSeconds, 5);
    expect(s.intervalSeconds, 30);
    expect(s.touchToShoot, isTrue);
    expect(s.filePrefix, 'Job1');
  });
}
