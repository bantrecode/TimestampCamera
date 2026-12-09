import 'package:flutter/material.dart';

import '../../domain/entities/camera_entities.dart';

class FlashButton extends StatelessWidget {
  const FlashButton({super.key, required this.mode, required this.onTap, required this.tooltip});
  final FlashSetting mode;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final icon = switch (mode) {
      FlashSetting.off => Icons.flash_off,
      FlashSetting.auto => Icons.flash_auto,
      FlashSetting.on => Icons.flash_on,
      FlashSetting.torch => Icons.highlight,
    };
    return IconButton(tooltip: tooltip, color: Colors.white, onPressed: onTap, icon: Icon(icon));
  }
}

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
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(24)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final z in stops)
            GestureDetector(
              onTap: () => onZoom(z),
              child: Container(
                width: 44,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: (status.zoom - z).abs() < 0.08 ? Colors.amber : Colors.transparent,
                ),
                child: Text(
                  '${z == z.roundToDouble() ? z.toInt() : z}x',
                  style: TextStyle(
                    color: (status.zoom - z).abs() < 0.08 ? Colors.black : Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ShutterButton extends StatelessWidget {
  const ShutterButton({super.key, required this.onTap, required this.busy, required this.label});
  final VoidCallback onTap;
  final bool busy;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: busy ? null : onTap,
        child: Container(
          width: 78,
          height: 78,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4)),
          child: DecoratedBox(
            decoration: BoxDecoration(shape: BoxShape.circle, color: busy ? Colors.grey : Colors.white),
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
      ..color = Colors.white54
      ..strokeWidth = 1;
    for (var i = 1; i < 3; i++) {
      canvas.drawLine(Offset(size.width * i / 3, 0), Offset(size.width * i / 3, size.height), p);
      canvas.drawLine(Offset(0, size.height * i / 3), Offset(size.width, size.height * i / 3), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Steadiness pill: green when steady, amber while moving.
class StabilityIndicator extends StatelessWidget {
  const StabilityIndicator({super.key, required this.steady, required this.steadyLabel, required this.holdLabel});
  final bool steady;
  final String steadyLabel;
  final String holdLabel;

  @override
  Widget build(BuildContext context) {
    final color = steady ? Colors.greenAccent : Colors.amber;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(16)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(steady ? Icons.check_circle : Icons.vibration, size: 14, color: color),
        const SizedBox(width: 5),
        Text(steady ? steadyLabel : holdLabel, style: TextStyle(color: color, fontSize: 12)),
      ]),
    );
  }
}

class FocusReticle extends StatelessWidget {
  const FocusReticle({super.key, required this.locked});
  final bool locked;

  @override
  Widget build(BuildContext context) => Container(
        width: 68,
        height: 68,
        decoration: BoxDecoration(
          border: Border.all(color: locked ? Colors.redAccent : Colors.amber, width: 2),
          borderRadius: BorderRadius.circular(8),
        ),
      );
}
