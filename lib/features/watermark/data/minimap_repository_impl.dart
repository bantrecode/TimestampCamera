import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/graphics/minimap_painter.dart';
import '../../location/domain/entities/location_info.dart';
import '../domain/repositories/minimap_repository.dart';
import '../domain/tile_math.dart';

class MinimapRepositoryImpl implements MinimapRepository {
  static const zoom = 17;
  static const _outSize = 512.0;
  static const _maxCachedTiles = 300;

  /// OpenStreetMap's tile policy requires an identifying User-Agent.
  static const _userAgent = 'TimestampCamera/1.5';

  String? _lastOut;
  String? _fetching;

  Future<Directory> _tileDir() async {
    final d = Directory(p.join((await getTemporaryDirectory()).path, 'minimap_tiles'));
    await d.create(recursive: true);
    return d;
  }

  File _tileFile(Directory d, int x, int y) => File(p.join(d.path, '${zoom}_${x}_$y.png'));

  @override
  Future<String?> render(LocationInfo location) async {
    try {
      final dir = await _tileDir();
      final b = TileMath.block(location.latitude, location.longitude, zoom);
      final images = <ui.Image>[];
      var complete = true;
      for (final t in b.tiles) {
        final f = _tileFile(dir, t.x, t.y);
        if (!await f.exists()) {
          complete = false;
          break;
        }
        final codec = await ui.instantiateImageCodec(await f.readAsBytes());
        images.add((await codec.getNextFrame()).image);
        codec.dispose();
      }
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec, const Rect.fromLTWH(0, 0, _outSize, _outSize));
      const size = Size(_outSize, _outSize);
      if (complete) {
        canvas.save();
        canvas.translate(_outSize / 2 - b.px, _outSize / 2 - b.py);
        for (var i = 0; i < images.length; i++) {
          canvas.drawImage(images[i], Offset((i % 3) * 256.0, (i ~/ 3) * 256.0), Paint());
        }
        canvas.restore();
      } else {
        MinimapPainter.paintSchematic(canvas, size);
      }
      MinimapPainter.paintOverlay(canvas, size, hasTiles: complete);
      for (final i in images) {
        i.dispose();
      }
      final pic = rec.endRecording();
      final img = await pic.toImage(_outSize.toInt(), _outSize.toInt());
      pic.dispose();
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      if (data == null) return null;
      final old = _lastOut;
      final out = File(p.join((await getTemporaryDirectory()).path, 'minimap_out_${DateTime.now().microsecondsSinceEpoch}.png'));
      await out.writeAsBytes(data.buffer.asUint8List(), flush: true);
      _lastOut = out.path;
      if (old != null) {
        try {
          await File(old).delete();
        } catch (_) {}
      }
      return out.path;
    } catch (_) {
      return null; // a missing mini-map must never fail a capture
    }
  }

  @override
  Future<void> prefetch(LocationInfo location) async {
    final b = TileMath.block(location.latitude, location.longitude, zoom);
    final key = '${b.tiles[4].x}/${b.tiles[4].y}';
    if (_fetching == key) return;
    _fetching = key;
    final client = HttpClient()
      ..userAgent = _userAgent
      ..connectionTimeout = const Duration(seconds: 6);
    try {
      final dir = await _tileDir();
      for (final t in b.tiles) {
        final f = _tileFile(dir, t.x, t.y);
        if (await f.exists()) continue;
        final req = await client.getUrl(Uri.parse('https://tile.openstreetmap.org/$zoom/${t.x}/${t.y}.png'));
        final res = await req.close().timeout(const Duration(seconds: 8));
        if (res.statusCode != 200) {
          await res.drain<void>();
          continue;
        }
        final bytes = await res.fold<List<int>>([], (a, c) => a..addAll(c));
        await f.writeAsBytes(bytes, flush: true);
      }
      await _trim(dir);
    } catch (_) {
      _fetching = null; // offline or blocked: retry on the next location change
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _trim(Directory d) async {
    final files = await d.list().where((e) => e is File).cast<File>().toList();
    if (files.length <= _maxCachedTiles) return;
    files.sort((a, b) => a.lastModifiedSync().compareTo(b.lastModifiedSync()));
    for (final f in files.take(files.length - _maxCachedTiles)) {
      try {
        await f.delete();
      } catch (_) {}
    }
  }
}
