// Generates assets/icon/*.png. Run: flutter test tool/gen_icon_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

Future<void> _write(String path, double size, {required bool background}) async {
  final rec = ui.PictureRecorder();
  final c = ui.Canvas(rec);
  final s = size;
  if (background) {
    c.drawRect(ui.Rect.fromLTWH(0, 0, s, s), ui.Paint()..color = const ui.Color(0xFF1B1B1F));
  }
  // Foreground is kept inside the central 66% (adaptive-icon safe zone).
  final cx = s / 2, cy = s / 2;
  final body = ui.RRect.fromRectAndRadius(
    ui.Rect.fromCenter(center: ui.Offset(cx, cy + s * 0.02), width: s * 0.56, height: s * 0.40),
    ui.Radius.circular(s * 0.06),
  );
  final amber = ui.Paint()..color = const ui.Color(0xFFFFB300);
  c.drawRRect(body, amber);
  c.drawRRect(
    ui.RRect.fromRectAndRadius(
      ui.Rect.fromCenter(center: ui.Offset(cx - s * 0.12, cy - s * 0.2), width: s * 0.18, height: s * 0.07),
      ui.Radius.circular(s * 0.02),
    ),
    amber,
  );
  c.drawCircle(ui.Offset(cx, cy + s * 0.02), s * 0.13, ui.Paint()..color = const ui.Color(0xFF1B1B1F));
  c.drawCircle(ui.Offset(cx, cy + s * 0.02), s * 0.09, ui.Paint()..color = const ui.Color(0xFFFFFFFF));
  // Clock hands = "timestamp".
  final hand = ui.Paint()
    ..color = const ui.Color(0xFF1B1B1F)
    ..strokeWidth = s * 0.014
    ..strokeCap = ui.StrokeCap.round;
  c.drawLine(ui.Offset(cx, cy + s * 0.02), ui.Offset(cx, cy - s * 0.035), hand);
  c.drawLine(ui.Offset(cx, cy + s * 0.02), ui.Offset(cx + s * 0.04, cy + s * 0.04), hand);
  final img = await rec.endRecording().toImage(size.toInt(), size.toInt());
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(data!.buffer.asUint8List());
}

void main() {
  test('generate icons', () async {
    await TestWidgetsFlutterBinding.ensureInitialized().runAsync(() async {
      await _write('assets/icon/icon.png', 1024, background: true);
      await _write('assets/icon/icon_foreground.png', 1024, background: false);
    });
  });
}
