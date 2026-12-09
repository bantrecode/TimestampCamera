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
}
