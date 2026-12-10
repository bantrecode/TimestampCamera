import 'package:flutter/material.dart';

import '../../domain/entities/camera_entities.dart';

/// Round semi-transparent button used over the camera preview.
class GlassButton extends StatelessWidget {
  const GlassButton({super.key, required this.icon, required this.onTap, required this.tooltip, this.active = false, this.label});
  final IconData icon;
  final VoidCallback? onTap;
  final String tooltip;
  final bool active;

  /// Small text next to the icon (e.g. "5s").
  final String? label;

  @override
  Widget build(BuildContext context) {
    final color = active ? Colors.black : Colors.white;
    return Semantics(
      button: true,
      label: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 44,
          constraints: const BoxConstraints(minWidth: 44),
          padding: EdgeInsets.symmetric(horizontal: label == null ? 0 : 12),
          decoration: BoxDecoration(
            color: active ? const Color(0xFFFFB300) : Colors.black.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: onTap == null ? Colors.white30 : color, size: 22),
            if (label != null) ...[
              const SizedBox(width: 4),
              Text(label!, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13)),
            ],
          ]),
        ),
      ),
    );
  }
}

IconData flashIcon(FlashSetting mode) => switch (mode) {
      FlashSetting.off => Icons.flash_off_rounded,
      FlashSetting.auto => Icons.flash_auto_rounded,
      FlashSetting.on => Icons.flash_on_rounded,
      FlashSetting.torch => Icons.flashlight_on_rounded,
    };

/// Zoom shortcuts (0.5x / 1x / 2x) filtered by what the lens supports.
class ZoomButtons extends StatelessWidget {
  const ZoomButtons({super.key, required this.status, required this.onZoom});
  final CameraStatus status;
  final ValueChanged<double> onZoom;

  @override
  Widget build(BuildContext context) {
    final stops = [0.5, 1.0, 2.0].where((z) => z >= status.minZoom - 0.01 && z <= status.maxZoom + 0.01).toList();
    if (stops.length < 2) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(24)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (final z in stops)
          GestureDetector(
            onTap: () => onZoom(z),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 46,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(17),
                color: (status.zoom - z).abs() < 0.08 ? const Color(0xFFFFB300) : Colors.transparent,
              ),
              child: Text(
                '${z == z.roundToDouble() ? z.toInt() : z}x',
                style: TextStyle(
                  color: (status.zoom - z).abs() < 0.08 ? Colors.black : Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

class ShutterButton extends StatelessWidget {
  const ShutterButton({super.key, required this.onTap, required this.busy, required this.label, this.recording = false, this.videoMode = false});
  final VoidCallback onTap;
  final bool busy;
  final String label;

  /// Video mode: idle button is red instead of white.
  final bool videoMode;

  /// Interval shooting running: shows a stop square.
  final bool recording;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: busy ? null : onTap,
        child: Container(
          width: 80,
          height: 80,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4)),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            decoration: BoxDecoration(
              shape: recording ? BoxShape.rectangle : BoxShape.circle,
              borderRadius: recording ? BorderRadius.circular(14) : null,
              color: recording || videoMode ? Colors.redAccent : (busy ? Colors.grey : Colors.white),
            ),
            margin: EdgeInsets.all(recording ? 16 : 0),
            child: busy
                ? const Padding(
                    padding: EdgeInsets.all(18),
                    child: CircularProgressIndicator(strokeWidth: 3, color: Colors.black54),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

/// Photo / Video switch shown above the shutter.
class ModeSwitch extends StatelessWidget {
  const ModeSwitch({super.key, required this.mode, required this.onChanged, required this.photoLabel, required this.videoLabel});
  final CaptureMode mode;
  final ValueChanged<CaptureMode> onChanged;
  final String photoLabel;
  final String videoLabel;

  @override
  Widget build(BuildContext context) {
    Widget item(CaptureMode m, String text) {
      final on = mode == m;
      return GestureDetector(
        onTap: () => onChanged(m),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: on ? const Color(0xFFFFB300) : Colors.transparent,
          ),
          child: Text(text, style: TextStyle(color: on ? Colors.black : Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(19)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [item(CaptureMode.photo, photoLabel), item(CaptureMode.video, videoLabel)]),
    );
  }
}

class GridLines extends StatelessWidget {
  const GridLines({super.key});
  @override
  Widget build(BuildContext context) => IgnorePointer(child: CustomPaint(painter: _GridPainter(), size: Size.infinite));
}

class _GridPainter extends CustomPainter {
  const _GridPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white38
      ..strokeWidth = 1;
    for (var i = 1; i < 3; i++) {
      canvas.drawLine(Offset(size.width * i / 3, 0), Offset(size.width * i / 3, size.height), p);
      canvas.drawLine(Offset(0, size.height * i / 3), Offset(size.width, size.height * i / 3), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Small status pill (steadiness, GPS).
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.icon, required this.text, required this.color});
  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), borderRadius: BorderRadius.circular(16)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(text, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
        ]),
      );
}

class FocusReticle extends StatelessWidget {
  const FocusReticle({super.key, required this.locked});
  final bool locked;

  @override
  Widget build(BuildContext context) => Container(
        width: 70,
        height: 70,
        decoration: BoxDecoration(
          border: Border.all(color: locked ? Colors.redAccent : const Color(0xFFFFB300), width: 2),
          borderRadius: BorderRadius.circular(10),
        ),
      );
}
