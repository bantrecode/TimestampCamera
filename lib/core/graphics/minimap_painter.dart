import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

/// Draws the mini-map: map tiles when we have them, otherwise a plain
/// locator grid, then a pin and a north arrow. Shared by the saved image and
/// the on-screen preview so both look the same.
class MinimapPainter extends CustomPainter {
  const MinimapPainter();

  @override
  void paint(Canvas canvas, Size size) {
    paintSchematic(canvas, size);
    paintOverlay(canvas, size, hasTiles: false);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;

  /// Offline fallback: pale background with a street-like grid.
  static void paintSchematic(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = const Color(0xFFEFEBE3));
    final minor = Paint()
      ..color = const Color(0xFFD9D3C7)
      ..strokeWidth = s.width * 0.012;
    final major = Paint()
      ..color = const Color(0xFFFFFFFF)
      ..strokeWidth = s.width * 0.03;
    for (var i = 1; i < 6; i++) {
      final t = s.width * i / 6;
      canvas.drawLine(Offset(t, 0), Offset(t, s.height), i == 3 ? major : minor);
      canvas.drawLine(Offset(0, t), Offset(s.width, t), i == 3 ? major : minor);
    }
  }

  /// Pin, north arrow, border (and the OpenStreetMap credit when tiles are shown).
  static void paintOverlay(Canvas canvas, Size s, {required bool hasTiles}) {
    final c = s.center(Offset.zero);
    final r = s.width * 0.06;
    // Pin: a drop shape pointing at the exact spot.
    final path = Path()
      ..moveTo(c.dx, c.dy)
      ..lineTo(c.dx - r * 0.8, c.dy - r * 1.5)
      ..arcToPoint(Offset(c.dx + r * 0.8, c.dy - r * 1.5), radius: Radius.circular(r), clockwise: true)
      ..close();
    canvas.drawShadow(path, const Color(0xFF000000), 3, true);
    canvas.drawPath(path, Paint()..color = const Color(0xFFE53935));
    canvas.drawCircle(Offset(c.dx, c.dy - r * 1.6), r * 0.38, Paint()..color = const Color(0xFFFFFFFF));

    // North arrow, top-left.
    final n = Offset(s.width * 0.12, s.height * 0.16);
    final a = s.width * 0.07;
    canvas.drawPath(
      Path()
        ..moveTo(n.dx, n.dy - a)
        ..lineTo(n.dx + a * 0.55, n.dy + a * 0.6)
        ..lineTo(n.dx, n.dy + a * 0.25)
        ..lineTo(n.dx - a * 0.55, n.dy + a * 0.6)
        ..close(),
      Paint()..color = const Color(0xFF263238),
    );
    _text(canvas, 'N', Offset(n.dx, n.dy + a * 1.1), s.width * 0.075, const Color(0xFF263238), center: true);

    if (hasTiles) {
      _text(canvas, '© OpenStreetMap', Offset(s.width - s.width * 0.02, s.height - s.width * 0.05), s.width * 0.04, const Color(0xFF37474F), right: true);
    }
    canvas.drawRect(
      Offset.zero & s,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s.width * 0.02
        ..color = const Color(0xFFFFFFFF),
    );
  }

  static void _text(Canvas canvas, String t, Offset at, double size, Color color, {bool center = false, bool right = false}) {
    final p = ui.ParagraphBuilder(ui.ParagraphStyle(textDirection: TextDirection.ltr))
      ..pushStyle(ui.TextStyle(color: color, fontSize: size, fontWeight: FontWeight.w700))
      ..addText(t);
    final para = p.build()..layout(const ui.ParagraphConstraints(width: 1000));
    final w = para.longestLine;
    final x = center ? at.dx - w / 2 : (right ? at.dx - w : at.dx);
    canvas.drawParagraph(para, Offset(x, at.dy));
  }

}
