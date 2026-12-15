import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timestamp_camera/features/inventory/data/ai_label_reader.dart';
import 'package:timestamp_camera/features/inventory/data/ai_sync_service.dart';
import 'package:timestamp_camera/features/inventory/domain/device_entry.dart';
import 'package:timestamp_camera/features/inventory/data/xlsx_writer.dart';
import 'package:timestamp_camera/features/inventory/domain/device_info_parser.dart';

void main() {
  barcodeTests();
  aiTests();
  offlineQueueTests();
  modelPickTests();
  multiMacTests();
  sonyLabelTests();
  group('DeviceInfoParser', () {
    test('same-line labels', () {
      final i = DeviceInfoParser.parse('Model: DS-2CD2143G0-I\nS/N: 1234567890AB\nMAC: 00:1A:2B:3C:4D:5E');
      expect((i.model, i.serial, i.mac), ('DS-2CD2143G0-I', '1234567890AB', '00:1A:2B:3C:4D:5E'));
    });

    test('value on the following line and dashed MAC', () {
      final i = DeviceInfoParser.parse('Serial No\nSN7788ZZ\nMAC ID\n00-1a-2b-3c-4d-5e');
      expect((i.serial, i.mac), ('SN7788ZZ', '00:1A:2B:3C:4D:5E'));
    });

    test('contiguous MAC and letter O fixed to zero', () {
      expect(DeviceInfoParser.parse('MAC: 001A2B3C4D5E').mac, '00:1A:2B:3C:4D:5E');
      expect(DeviceInfoParser.parse('MAC OO:1A:2B:3C:4D:5E').mac, '00:1A:2B:3C:4D:5E');
    });

    test('Vietnamese Samsung carton label', () {
      final i = DeviceInfoParser.parse(
        'Mẫu Sản Phẩm :\nQM55C\nMã Sản Phẩm :\nLH55QMCEBGCXXV\nSố thứ tự: 0S11HNFL800038\nNăm sản xuất: Tháng 08.2026',
      );
      expect((i.model, i.serial), ('QM55C', '0S11HNFL800038'));
    });

    test('label without a Model caption (DeWalt)', () {
      final i = DeviceInfoParser.parse('XR\nS/N: 014397\n2026 18-47-5\nDCD806N');
      expect((i.serial, i.model), ('014397', 'DCD806N'));
    });

    test('Model beats P/N (ASUS mouse)', () {
      final i = DeviceInfoParser.parse(
        'TUF GAMING M4 AIR\nS/N:N1MPKR019830\nP/N:90MP02K0-BMUA00\nMODEL: P307',
      );
      expect((i.serial, i.model), ('N1MPKR019830', 'P307'));
    });

    test('bare MAC with no label, nothing found otherwise', () {
      expect(DeviceInfoParser.parse('abc\n AA:BB:CC:DD:EE:FF \nxyz').mac, 'AA:BB:CC:DD:EE:FF');
      expect(DeviceInfoParser.parse('hello world').isEmpty, isTrue);
    });
  });

  group('XlsxWriter', () {
    test('produces a zip with the sheet, escaping text', () {
      final bytes = XlsxWriter.build(sheetName: 'Log', header: ['A', 'B'], rows: [
        ['x & <y>', 5],
      ]);
      final a = ZipDecoder().decodeBytes(bytes);
      final sheet = utf8.decode(a.findFile('xl/worksheets/sheet1.xml')!.content as List<int>);
      expect(sheet, contains('x &amp; &lt;y&gt;'));
      expect(sheet, contains('<v>5</v>'));
      expect(a.findFile('xl/workbook.xml'), isNotNull);
    });

    test('column names', () {
      expect([XlsxWriter.columnName(0), XlsxWriter.columnName(25), XlsxWriter.columnName(26)], ['A', 'Z', 'AA']);
    });
  });
}

void barcodeTests() {
  group('withBarcodes', () {
    test('barcode serial and MAC beat OCR guess', () {
      final i = DeviceInfoParser.withBarcodes(
        const DeviceInfo(serial: 'WRONG1', mac: '', model: 'X1'),
        ['001A2B3C4D5E', 'SN12345678'],
      );
      expect((i.serial, i.mac, i.model), ('SN12345678', '00:1A:2B:3C:4D:5E', 'X1'));
    });

    test('labelled QR content', () {
      final i = DeviceInfoParser.withBarcodes(const DeviceInfo(), ['S/N: ABC12345\nMAC: AA:BB:CC:DD:EE:FF']);
      expect((i.serial, i.mac), ('ABC12345', 'AA:BB:CC:DD:EE:FF'));
    });

    test('no codes keeps OCR values', () {
      expect(DeviceInfoParser.withBarcodes(const DeviceInfo(serial: 'S1S1S1'), const []).serial, 'S1S1S1');
    });
  });
}

void aiTests() {
  group('AiLabelReader.parseResponse', () {
    test('reads Gemini JSON and normalises MAC', () {
      const body =
          '{"candidates":[{"content":{"parts":[{"text":"{\\"serial\\":\\"0S11HNFL800038\\",\\"macs\\":[{\\"type\\":\\"\\",\\"address\\":\\"001a2b3c4d5e\\"}],\\"model\\":\\"\\",\\"partNumber\\":\\"LH55QMCEBGCXXV\\",\\"confident\\":true}"}]}}]}';
      final i = AiLabelReader.parseResponse(body)!;
      expect((i.serial, i.mac, i.model), ('0S11HNFL800038', '00:1A:2B:3C:4D:5E', 'LH55QMCEBGCXXV'));
      expect(AiLabelReader.confident(body), isTrue);
    });

    test('garbage gives null', () {
      expect(AiLabelReader.parseResponse('nope'), isNull);
    });
  });
}

void multiMacTests() {
  group('multiple MACs', () {
    test('Sony MAC-E / MAC-W / MAC-B', () {
      final i = DeviceInfoParser.parse(
        'MAC-E 58:18:62:47:93:83\nMAC-W 3C:EF:A5:16:C5:2F\nMAC-B 3C:EF:A5:16:C5:30',
      );
      expect(
        i.mac,
        'LAN: 58:18:62:47:93:83\nWi-Fi: 3C:EF:A5:16:C5:2F\nBT: 3C:EF:A5:16:C5:30',
      );
    });

    test('single MAC stays bare; hex serial is not a MAC', () {
      expect(DeviceInfoParser.parse('MAC: 00:1A:2B:3C:4D:5E').mac, '00:1A:2B:3C:4D:5E');
      expect(DeviceInfoParser.parse('S/N: 001A2B3C4D5E').mac, '');
    });

    test('AI response with several MACs', () {
      const body =
          '{"candidates":[{"content":{"parts":[{"text":"{\\"serial\\":\\"\\",\\"macs\\":[{\\"type\\":\\"LAN\\",\\"address\\":\\"581862479383\\"},{\\"type\\":\\"Wi-Fi\\",\\"address\\":\\"3C:EF:A5:16:C5:2F\\"}],\\"model\\":\\"FW-55BZ40L/1AF1\\",\\"partNumber\\":\\"\\",\\"confident\\":true}"}]}}]}';
      final i = AiLabelReader.parseResponse(body)!;
      expect(i.mac, 'LAN: 58:18:62:47:93:83\nWi-Fi: 3C:EF:A5:16:C5:2F');
      expect(i.model, 'FW-55BZ40L/1AF1');
    });
  });
}

void modelPickTests() {
  group('AiLabelReader.pickModels', () {
    test('best stable Flash first, no image/tts/embedding, aliases last', () {
      String m(String n, [List<String> methods = const ['generateContent']]) =>
          '{"name":"models/$n","supportedGenerationMethods":${methods.map((e) => '"$e"').toList()}}';
      final body = '{"models":[${[
        m('gemini-2.5-flash'),
        m('gemini-3.5-flash-lite'),
        m('gemini-3.5-flash'),
        m('gemini-4-flash-preview-05'),
        m('gemini-flash-latest'),
        m('gemini-3.5-flash-image'),
        m('gemini-3.5-flash-tts'),
        m('gemini-embedding-001', ['embedContent']),
        m('gemini-3.5-pro'),
      ].join(',')}]}';
      expect(AiLabelReader.pickModels(body), [
        'gemini-3.5-flash-lite',
        'gemini-3.5-flash',
        'gemini-2.5-flash',
        'gemini-4-flash-preview-05',
        'gemini-flash-latest',
      ]);
      expect(AiLabelReader.pickModels('oops'), isEmpty);
    });
  });
}

void offlineQueueTests() {
  group('offline queue', () {
    final base = DeviceEntry(takenAt: DateTime(2026, 12, 15), serial: 'OCR123', model: '', aiPending: true);

    test('confident AI overwrites, blanks always filled, pending cleared', () {
      final r = AiReadResult(
        info: const DeviceInfo(serial: 'AI999999', model: 'QM55C'),
        confident: true,
      );
      final e = AiSyncService.merge(base, r);
      expect((e.serial, e.model, e.aiPending), ('AI999999', 'QM55C', false));
    });

    test('unsure AI only fills blanks', () {
      final r = AiReadResult(info: const DeviceInfo(serial: 'AI999999', model: 'QM55C'));
      final e = AiSyncService.merge(base, r);
      expect((e.serial, e.model), ('OCR123', 'QM55C'));
    });

    test('entry JSON keeps new fields and reads old rows', () {
      final e = DeviceEntry(takenAt: DateTime(2026), photoPath: '/a.jpg', photoWidth: 4000, photoHeight: 3000, aiPending: true);
      final back = DeviceEntry.fromJson(e.toJson());
      expect((back.photoPath, back.photoWidth, back.aiPending), ('/a.jpg', 4000, true));
      expect(DeviceEntry.fromJson({'takenAt': '2026-01-01T00:00:00'}).aiPending, isFalse);
    });
  });
}

void sonyLabelTests() {
  group('Sony label with QR list', () {
    const text = 'FW-55BZ40L/1AF1\nMAC-E\nMAC-B\nMAC-W 3C:EF:A5:16:C5:2F';
    final ocr = DeviceInfoParser.parse(text);

    test('full printed model survives a shorter barcode model', () {
      expect(ocr.model, 'FW-55BZ40L/1AF1');
      expect(DeviceInfoParser.fuller('FW-55BZ40L', 'FW-55BZ40L/1AF1'), 'FW-55BZ40L/1AF1');
    });

    test('comma QR keeps MACs, tags them E/W/B, and invents no serial', () {
      final i = DeviceInfoParser.withBarcodes(
        ocr,
        ['FW-55BZ40L,4600269,58:18:62:47:93:83,3C:EF:A5:16:C5:2F,3C:EF:A5:16:C5:30,B0000B9BD741'],
        ocrText: text,
      );
      expect(i.serial, '');
      expect(i.mac, 'LAN: 58:18:62:47:93:83\nWi-Fi: 3C:EF:A5:16:C5:2F\nBT: 3C:EF:A5:16:C5:30');
      expect(i.model, 'FW-55BZ40L/1AF1');
    });

    test('labelled comma QR still gives its serial', () {
      final i = DeviceInfoParser.withBarcodes(const DeviceInfo(), ['SN:ABC12345,MAC:AA:BB:CC:DD:EE:FF']);
      expect((i.serial, i.mac), ('ABC12345', 'AA:BB:CC:DD:EE:FF'));
    });

    test('AI merge: richer MAC list and longer model win even when unsure', () {
      final m = AiSyncService.mergeInfo(
        const DeviceInfo(mac: '58:18:62:47:93:83\n3C:EF:A5:16:C5:2F', model: 'FW-55BZ40L/1AF1'),
        const DeviceInfo(mac: 'LAN: 58:18:62:47:93:83\nWi-Fi: 3C:EF:A5:16:C5:2F\nBT: 3C:EF:A5:16:C5:30', model: 'FW-55BZ40L', serial: 'X1234567'),
        false,
      );
      expect(m.mac.contains('BT:'), isTrue);
      expect(m.model, 'FW-55BZ40L/1AF1');
      expect(m.serial, 'X1234567');
    });
  });
}
