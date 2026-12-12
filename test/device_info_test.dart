import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timestamp_camera/features/inventory/data/xlsx_writer.dart';
import 'package:timestamp_camera/features/inventory/domain/device_info_parser.dart';

void main() {
  barcodeTests();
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
