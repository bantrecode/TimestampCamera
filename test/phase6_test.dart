import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:timestamp_camera/core/time/ntp_clock.dart';
import 'package:timestamp_camera/core/utils/file_hash.dart';
import 'package:timestamp_camera/features/gallery/data/pdf_report_builder.dart';
import 'package:timestamp_camera/features/gallery/domain/entities/photo_record.dart';
import 'package:timestamp_camera/features/watermark/domain/entities/watermark_config.dart';
import 'package:timestamp_camera/features/watermark/domain/entities/watermark_templates.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SHA-256', () {
    test('matches the known digest of "abc"', () async {
      final dir = await Directory.systemTemp.createTemp('hash');
      final f = File('${dir.path}/a.bin')..writeAsBytesSync('abc'.codeUnits);
      expect(await FileHash.sha256Of(f.path), 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
      await dir.delete(recursive: true);
    });
  });

  group('SNTP', () {
    test('request is 48 bytes, client mode, carries transmit time', () {
      final t = DateTime.utc(2026, 12, 10, 12);
      final b = Sntp.buildRequest(t);
      expect(b.length, 48);
      expect(b[0], 0x1B);
      expect(b.sublist(40, 48).any((x) => x != 0), isTrue);
    });

    Uint8List reply(DateTime t2, DateTime t3) {
      final b = Uint8List(48);
      b[0] = 0x24; // LI 0, VN 4, mode 4
      b[1] = 2;
      final tmp2 = Sntp.buildRequest(t2).sublist(40, 48);
      final tmp3 = Sntp.buildRequest(t3).sublist(40, 48);
      b.setRange(32, 40, tmp2);
      b.setRange(40, 48, tmp3);
      return b;
    }

    test('computes the offset of a server 5 s ahead', () {
      final sent = DateTime.utc(2026, 12, 10, 12, 0, 0);
      final received = sent.add(const Duration(milliseconds: 100));
      final server = sent.add(const Duration(seconds: 5, milliseconds: 50));
      final off = Sntp.offsetFromReply(reply(server, server), sent, received)!;
      expect(off.inMilliseconds, closeTo(5000, 2));
    });

    test('rejects short replies and kiss-o-death', () {
      final now = DateTime.now();
      expect(Sntp.offsetFromReply(Uint8List(10), now, now), isNull);
      final kod = reply(now, now)..[1] = 0;
      expect(Sntp.offsetFromReply(kod, now, now), isNull);
    });
  });

  group('templates', () {
    test('every id applies and yields fields', () {
      for (final id in WatermarkTemplates.ids) {
        final c = WatermarkTemplates.apply(id, const WatermarkConfig());
        expect(c.templateId, id);
        expect(c.fields, isNotEmpty);
      }
      expect(WatermarkTemplates.ids.length, 8);
    });
  });

  group('PDF report', () {
    test('creates a valid PDF with one page per photo', () async {
      final dir = await Directory.systemTemp.createTemp('pdf');
      final rec = PhotoRecord(
        path: '${dir.path}/missing.jpg', // unreadable image falls back to a placeholder
        takenAt: DateTime(2026, 12, 10, 8, 30),
        address: 'Đường Nguyễn Huệ, Quận 1',
        latitude: 10.77,
        longitude: 106.7,
        note: 'Kiểm tra hiện trường',
        width: 4000,
        height: 3000,
        sizeBytes: 3 * 1048576,
        sha256: 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
      final path = await const PdfReportBuilder().build(
        [rec, rec],
        PdfReportLabels(
          title: 'Báo cáo',
          generatedAt: 'now',
          pageOf: (p, t) => '$p/$t',
          dateTime: 'Time',
          address: 'Address',
          coordinates: 'Coords',
          note: 'Note',
          size: 'Size',
          sha256: 'SHA',
          noLocation: 'none',
        ),
        outputDir: dir.path,
      );
      final bytes = File(path).readAsBytesSync();
      expect(String.fromCharCodes(bytes.sublist(0, 5)), '%PDF-');
      expect(String.fromCharCodes(bytes).contains('/Count 2'), isTrue);
      await dir.delete(recursive: true);
    });
  });
}
