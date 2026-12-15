import 'dart:convert';
import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../domain/device_entry.dart';
import 'xlsx_writer.dart';

/// Keeps device logs as JSON on the phone (one file per log name) and turns
/// them into an .xlsx on demand. Nothing leaves the device.
class DeviceLogStore {
  /// Letters, digits, dash and underscore only, so the name is a safe file name.
  static String safeName(String raw) {
    final s = raw
        .trim()
        .replaceAll(RegExp(r'[^\p{L}\p{N}_\-]+', unicode: true), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return s.isEmpty ? 'DeviceLog' : s;
  }

  Future<File> _file(String name) async {
    final dir = Directory(
      p.join((await getApplicationSupportDirectory()).path, 'device_logs'),
    );
    await dir.create(recursive: true);
    return File(p.join(dir.path, '${safeName(name)}.json'));
  }

  Future<List<DeviceEntry>> load(String name) async {
    final f = await _file(name);
    if (!await f.exists()) return [];
    try {
      final v = jsonDecode(await f.readAsString());
      if (v is List) {
        return [
          for (final e in v)
            if (e is Map) DeviceEntry.fromJson(e.cast<String, dynamic>()),
        ];
      }
    } catch (_) {
      // corrupt log: treat as empty rather than crash
    }
    return [];
  }

  Future<List<DeviceEntry>> add(String name, DeviceEntry e) async {
    final list = [...await load(name), e];
    await (await _file(name)).writeAsString(
      jsonEncode([for (final x in list) x.toJson()]),
      flush: true,
    );
    return list;
  }

  /// Replaces the row identified by [old] (same time and photo). Returns false if it is gone.
  Future<bool> replace(String name, DeviceEntry old, DeviceEntry updated) async {
    final list = [...await load(name)];
    final i = list.indexWhere((e) => e.takenAt == old.takenAt && e.photoName == old.photoName);
    if (i < 0) return false;
    list[i] = updated;
    await (await _file(name)).writeAsString(
      jsonEncode([for (final x in list) x.toJson()]),
      flush: true,
    );
    return true;
  }

  Future<List<DeviceEntry>> removeAt(String name, int index) async {
    final list = [...await load(name)];
    if (index < 0 || index >= list.length) return list;
    list.removeAt(index);
    await (await _file(name)).writeAsString(
      jsonEncode([for (final x in list) x.toJson()]),
      flush: true,
    );
    return list;
  }

  /// All saved logs, newest first.
  Future<List<DeviceLogInfo>> listLogs() async {
    final dir = Directory(p.join((await getApplicationSupportDirectory()).path, 'device_logs'));
    if (!await dir.exists()) return [];
    final out = <DeviceLogInfo>[];
    await for (final e in dir.list()) {
      if (e is! File || p.extension(e.path) != '.json') continue;
      final name = p.basenameWithoutExtension(e.path);
      out.add(DeviceLogInfo(name: name, rows: (await load(name)).length, modified: (await e.lastModified())));
    }
    out.sort((a, b) => b.modified.compareTo(a.modified));
    return out;
  }

  Future<void> deleteLog(String name) async {
    final f = await _file(name);
    if (await f.exists()) await f.delete();
  }

  /// Builds `<name>.xlsx` in the cache folder and returns it, ready to share.
  Future<File> exportXlsx(String name, List<String> header) async {
    final entries = await load(name);
    final fmt = DateFormat('yyyy-MM-dd HH:mm:ss');
    final bytes = XlsxWriter.build(
      sheetName: safeName(name),
      header: header,
      rows: [
        for (var i = 0; i < entries.length; i++)
          [
            i + 1,
            fmt.format(entries[i].takenAt),
            entries[i].serial,
            entries[i].mac,
            entries[i].model,
            entries[i].note,
            entries[i].latitude,
            entries[i].longitude,
            entries[i].address,
            entries[i].photoName,
          ],
      ],
    );
    final out = File(
      p.join((await getTemporaryDirectory()).path, '${safeName(name)}.xlsx'),
    );
    await out.writeAsBytes(bytes, flush: true);
    return out;
  }
}

/// Summary of one saved log (one Excel file per project).
class DeviceLogInfo {
  const DeviceLogInfo({required this.name, required this.rows, required this.modified});
  final String name;
  final int rows;
  final DateTime modified;
}
