@Tags(["golden"])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timestamp_camera/features/watermark/domain/entities/watermark_config.dart';
import 'package:timestamp_camera/features/watermark/domain/entities/watermark_templates.dart';
import 'package:timestamp_camera/features/watermark/presentation/watermark_overlay.dart';

const _lines = [
  'Pile 4 - Block A',
  '07/03/2026 15:04:09',
  '10.776900, 106.700900 (±8 m)',
  '1 Nguyen Hue, District 1',
];

Widget _frame(String template, double width) {
  final config = WatermarkTemplates.apply(template, const WatermarkConfig());
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      child: SizedBox(
        width: width,
        height: width * 4 / 3,
        child: Stack(fit: StackFit.expand, children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF87CEEB), Color(0xFF5A4630)]),
            ),
          ),
          WatermarkOverlay(config: config, lines: _lines),
        ]),
      ),
    ),
  );
}

void main() {
  // Same template at two sizes: the font scales with width, so both goldens
  // must look identical apart from resolution.
  for (final template in ['minimal', 'construction', 'attendance']) {
    for (final width in [300.0, 600.0]) {
      testWidgets('$template @${width.toInt()}px', (tester) async {
        tester.view.physicalSize = Size(width, width * 4 / 3);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(_frame(template, width));
        await expectLater(find.byType(SizedBox).first, matchesGoldenFile('goldens/${template}_${width.toInt()}.png'));
      });
    }
  }

  testWidgets('overlay text height is proportional to width', (tester) async {
    Future<double> heightAt(double w) async {
      tester.view.physicalSize = Size(w, w * 4 / 3);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(_frame('full', w));
      return tester.getSize(find.text(_lines.first)).height;
    }

    addTearDown(tester.view.reset);
    final small = await heightAt(300);
    final big = await heightAt(600);
    expect(big / small, closeTo(2, 0.05));
  });
}
