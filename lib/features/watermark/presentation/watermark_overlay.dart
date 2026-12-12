import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/graphics/minimap_painter.dart';
import '../domain/entities/watermark_config.dart';

/// Flutter rendition of the native watermark. Uses the same width-relative
/// font size so it looks like the final photo at any size.
class WatermarkOverlay extends StatelessWidget {
  const WatermarkOverlay({super.key, required this.config, required this.lines});

  final WatermarkConfig config;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final hasLogo = config.logoPath.isNotEmpty;
    if (lines.isEmpty && !hasLogo && !config.minimap) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final inlineLogo = hasLogo && config.logoPlacement == LogoPlacement.withText;
      final standalone = hasLogo && !inlineLogo ? _standaloneLogo(w, c.maxHeight) : null;
      final size = w * config.fontScale;
      final pad = size * 0.6;
      final margin = w * 0.025 * config.marginScale;
      final align = switch (config.align) {
        WatermarkAlign.left => TextAlign.left,
        WatermarkAlign.center => TextAlign.center,
        WatermarkAlign.right => TextAlign.right,
      };
      final cross = switch (config.align) {
        WatermarkAlign.left => CrossAxisAlignment.start,
        WatermarkAlign.center => CrossAxisAlignment.center,
        WatermarkAlign.right => CrossAxisAlignment.end,
      };
      final alignment = switch (config.position) {
        WatermarkPosition.topLeft => Alignment.topLeft,
        WatermarkPosition.topRight => Alignment.topRight,
        WatermarkPosition.bottomLeft => Alignment.bottomLeft,
        WatermarkPosition.bottomRight => Alignment.bottomRight,
        WatermarkPosition.bottomCenter => Alignment.bottomCenter,
      };
      // No background box: text sits directly on the photo, shadow keeps it readable.
      return IgnorePointer(
        child: Stack(fit: StackFit.expand, children: [
          ?standalone,
          if (config.minimap) _minimapBox(w),
          Align(
          alignment: alignment,
          child: Padding(
            padding: EdgeInsets.all(margin),
            child: Padding(
              padding: EdgeInsets.all(pad),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: cross,
                children: [
                  if (inlineLogo)
                    Padding(
                      padding: EdgeInsets.only(bottom: lines.isEmpty ? 0 : pad * 0.5),
                      child: Image.file(File(config.logoPath), height: size * 2.6, errorBuilder: (_, _, _) => const SizedBox.shrink()),
                    ),
                  for (final line in lines)
                    Text(
                      line,
                      textAlign: align,
                      style: TextStyle(
                        color: Color(config.textColor).withValues(alpha: config.opacity),
                        fontSize: size,
                        fontFamily: _family(config.font),
                        height: 1.15,
                        fontWeight: config.bold ? FontWeight.bold : FontWeight.normal,
                        shadows: [Shadow(color: const Color(0xCC000000), blurRadius: size * 0.15, offset: Offset(0, size * 0.05))],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        ]),
      );
    });
  }

  /// Preview stand-in for the mini-map (the saved photo uses real tiles when cached).
  Widget _minimapBox(double w) {
    final side = w * config.minimapSize;
    final margin = w * 0.025 * config.marginScale;
    final alignment = switch (config.minimapPlacement) {
      MinimapPlacement.topLeft => Alignment.topLeft,
      MinimapPlacement.topRight => Alignment.topRight,
      MinimapPlacement.bottomLeft => Alignment.bottomLeft,
      MinimapPlacement.bottomRight => Alignment.bottomRight,
    };
    return Align(
      alignment: alignment,
      child: Padding(
        padding: EdgeInsets.all(margin),
        child: SizedBox(width: side, height: side, child: const CustomPaint(painter: MinimapPainter())),
      ),
    );
  }

  /// Corner / centre logo or the diagonal tiled pattern, mirroring the native renderer.
  Widget _standaloneLogo(double w, double h) {
    final lw = w * config.logoSize;
    Widget img() => Image.file(File(config.logoPath), width: lw, errorBuilder: (_, _, _) => SizedBox(width: lw));
    final faded = Opacity(opacity: config.logoOpacity, child: img());
    if (config.logoPlacement == LogoPlacement.tiled) {
      final reach = math.sqrt(w * w + h * h);
      return ClipRect(
        child: OverflowBox(
          maxWidth: reach,
          maxHeight: reach,
          child: Transform.rotate(
            angle: -math.pi / 6,
            child: SizedBox(
              width: reach,
              height: reach,
              child: Opacity(
                opacity: config.logoOpacity,
                child: Wrap(
                  spacing: lw * 1.4,
                  runSpacing: lw * 1.2,
                  alignment: WrapAlignment.center,
                  runAlignment: WrapAlignment.center,
                  children: [for (var i = 0; i < 80; i++) img()],
                ),
              ),
            ),
          ),
        ),
      );
    }
    final margin = w * 0.025 * config.marginScale;
    final alignment = switch (config.logoPlacement) {
      LogoPlacement.topLeft => Alignment.topLeft,
      LogoPlacement.topRight => Alignment.topRight,
      LogoPlacement.bottomLeft => Alignment.bottomLeft,
      LogoPlacement.bottomRight => Alignment.bottomRight,
      _ => Alignment.center,
    };
    return Align(
      alignment: alignment,
      child: Padding(
        padding: config.logoPlacement == LogoPlacement.center ? EdgeInsets.zero : EdgeInsets.all(margin),
        child: faded,
      ),
    );
  }
}

String? _family(WatermarkFont font) => switch (font) {
      WatermarkFont.sans => null,
      WatermarkFont.serif => 'serif',
      WatermarkFont.mono => 'monospace',
      WatermarkFont.condensed => 'sans-serif-condensed',
      WatermarkFont.rounded => 'sans-serif-medium',
      WatermarkFont.handwriting => 'cursive',
    };
