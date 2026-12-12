import 'package:flutter_test/flutter_test.dart';
import 'package:timestamp_camera/features/inventory/data/inventory_pdf_builder.dart';
import 'package:timestamp_camera/features/inventory/domain/device_entry.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('inventory report is a valid PDF, even when photos are missing', () async {
    final bytes = await const InventoryPdfBuilder().buildBytes(
      projectName: 'Site A',
      entries: [
        DeviceEntry(takenAt: DateTime(2026, 12, 12, 9, 30), serial: 'SN001', mac: 'AA:BB:CC:DD:EE:FF', model: 'X1', photoName: 'gone.jpg', latitude: 10.77, longitude: 106.7, address: 'Hà Nội'),
        DeviceEntry(takenAt: DateTime(2026, 12, 12, 9, 31), serial: 'SN002'),
      ],
      photoPaths: const {},
      labels: InventoryPdfLabels(
        title: 'Inventory',
        generatedAt: 'now',
        totalDevices: '2 devices',
        pageOf: (p, t) => '$p/$t',
        index: 'No.',
        time: 'Time',
        serial: 'S/N',
        mac: 'MAC',
        model: 'Model',
        note: 'Note',
        address: 'Address',
        coordinates: 'Coords',
        noPhoto: 'no photo',
      ),
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, greaterThan(1000));
  });
}
