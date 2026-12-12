import 'package:flutter_test/flutter_test.dart';
import 'package:timestamp_camera/features/watermark/domain/tile_math.dart';

void main() {
  test('equator / prime meridian is the centre of the world at zoom 1', () {
    final t = TileMath.toTile(0, 0, 1);
    expect(t.x, closeTo(1, 1e-9));
    expect(t.y, closeTo(1, 1e-9));
  });

  test('Ho Chi Minh City tile at zoom 17', () {
    final t = TileMath.toTile(10.7769, 106.7009, 17);
    expect(t.x.floor(), 104384);
    expect(t.y.floor(), 61588);
  });

  test('block has 9 tiles and the point lies inside the middle tile', () {
    final b = TileMath.block(10.7769, 106.7009, 17);
    expect(b.tiles.length, 9);
    expect(b.px, inInclusiveRange(256, 512));
    expect(b.py, inInclusiveRange(256, 512));
  });
}
