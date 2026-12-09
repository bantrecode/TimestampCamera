import 'dart:io';

import 'package:flutter/material.dart';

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
    if (lines.isEmpty && !hasLogo) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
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
      final bg = Color(config.backgroundColor);
      return IgnorePointer(
        child: Align(
          alignment: alignment,
          child: Padding(
            padding: EdgeInsets.all(margin),
            child: Container(
              padding: EdgeInsets.all(pad),
              decoration: BoxDecoration(
                color: bg.withValues(alpha: bg.a * config.opacity),
                borderRadius: BorderRadius.circular(pad * 0.5),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: cross,
                children: [
                  if (hasLogo)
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
                        shadows: [Shadow(color: const Color(0xCC000000), blurRadius: size * 0.08, offset: Offset(0, size * 0.04))],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    });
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
