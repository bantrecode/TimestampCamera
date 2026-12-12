import 'dart:math' as math;

/// Slippy-map tile maths (Web Mercator, as used by OpenStreetMap tiles).
class TileMath {
  const TileMath._();

  static const tileSize = 256;

  /// Fractional tile coordinates of a point at [zoom].
  static ({double x, double y}) toTile(double lat, double lon, int zoom) {
    final n = math.pow(2, zoom).toDouble();
    final latRad = lat.clamp(-85.0511, 85.0511) * math.pi / 180;
    final x = (lon + 180) / 360 * n;
    final y = (1 - math.log(math.tan(latRad) + 1 / math.cos(latRad)) / math.pi) / 2 * n;
    return (x: x, y: y);
  }

  /// The 3x3 block of tile indices around the point, row by row, with the
  /// point's pixel position inside that 768x768 block.
  static ({List<({int x, int y})> tiles, double px, double py}) block(double lat, double lon, int zoom) {
    final t = toTile(lat, lon, zoom);
    final cx = t.x.floor();
    final cy = t.y.floor();
    final n = math.pow(2, zoom).toInt();
    return (
      tiles: [
        for (var dy = -1; dy <= 1; dy++)
          for (var dx = -1; dx <= 1; dx++) (x: ((cx + dx) % n + n) % n, y: (cy + dy).clamp(0, n - 1)),
      ],
      px: (t.x - (cx - 1)) * tileSize,
      py: (t.y - (cy - 1)) * tileSize,
    );
  }
}
