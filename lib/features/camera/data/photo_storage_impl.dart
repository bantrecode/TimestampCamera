import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../domain/repositories/support_repositories.dart';

class PhotoStorageImpl implements PhotoStorage {
  Future<Directory> _dir() async {
    final base = await getApplicationDocumentsDirectory();
    final d = Directory(p.join(base.path, 'photos'));
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  @override
  Future<String> newPhotoPath({String suffix = '', String ext = 'jpg'}) async {
    final d = await _dir();
    final ts = DateTime.now().microsecondsSinceEpoch;
    return p.join(d.path, 'TS_$ts$suffix.$ext');
  }

  @override
  Future<void> deleteFile(String path) async {
    final f = File(path);
    if (await f.exists()) await f.delete();
  }

  @override
  Future<void> copyFile(String from, String to) async {
    await File(from).copy(to);
  }

  @override
  Future<String> pathForName(String baseName, {String ext = 'jpg'}) async {
    final d = await _dir();
    return _unique(d.path, baseName, ext);
  }

  String _unique(String dir, String base, String ext) {
    var candidate = p.join(dir, '$base.$ext');
    var n = 1;
    while (File(candidate).existsSync()) {
      candidate = p.join(dir, '${base}_$n.$ext');
      n++;
    }
    return candidate;
  }

  @override
  Future<String> rename(String path, String newBaseName) async {
    final file = File(path);
    final ext = p.extension(path).replaceFirst('.', '');
    final target = _unique(p.dirname(path), newBaseName, ext.isEmpty ? 'jpg' : ext);
    if (target == path) return path;
    try {
      await file.rename(target);
    } on FileSystemException {
      await file.copy(target);
      await file.delete();
    }
    return target;
  }
}
