import 'dart:io';

import '../../../core/network/connectivity.dart';
import '../domain/device_entry.dart';
import '../domain/device_info_parser.dart';
import 'ai_label_reader.dart';
import 'device_log_store.dart';
import 'text_ocr.dart';

/// Catches up rows that were saved offline from on-device OCR only: once the
/// phone is online again, each one is re-checked by AI from its photo.
class AiSyncService {
  AiSyncService({DeviceLogStore? store, AiLabelReader? reader})
      : _store = store ?? DeviceLogStore(),
        _reader = reader ?? AiLabelReader();

  final DeviceLogStore _store;
  final AiLabelReader _reader;
  static bool _running = false;

  /// AI wins when it is sure; otherwise it only fills blanks, so a value the
  /// user typed or OCR read is not replaced by a doubtful guess.
  static DeviceEntry merge(DeviceEntry e, AiReadResult r) {
    final i = r.info;
    if (i == null) return e;
    final m = mergeInfo(DeviceInfo(serial: e.serial, mac: e.mac, model: e.model), i, r.confident);
    return e.copyWith(serial: m.serial, mac: m.mac, model: m.model, aiPending: false);
  }

  /// Same rule for a live form: AI replaces a value only when it is confident
  /// (or the field is blank), and a longer printed model is never shortened.
  static DeviceInfo mergeInfo(DeviceInfo cur, DeviceInfo ai, bool confident) {
    String pick(String old, String v) => v.isEmpty ? old : (old.isEmpty || confident ? v : old);
    // A MAC list that covers every address already read is richer (it adds the
    // LAN / Wi-Fi / BT names), so it replaces the old one even if unsure.
    Set<String> addrs(String s) => {
      for (final p in s.split('\n')) DeviceInfoParser.normalizeMac(p.split(' ').last),
    }..remove('');
    final covers = ai.mac.isNotEmpty && addrs(ai.mac).containsAll(addrs(cur.mac));
    return DeviceInfo(
      serial: pick(cur.serial, ai.serial),
      mac: covers ? ai.mac : pick(cur.mac, ai.mac),
      model: DeviceInfoParser.fuller(pick(cur.model, ai.model), cur.model),
    );
  }

  /// Number of rows updated. Cheap when nothing is pending (no network used).
  Future<int> run() async {
    if (_running) return 0;
    _running = true;
    try {
      if ((await AiLabelReader.loadKey()).isEmpty) return 0;
      final pending = <(String, DeviceEntry)>[];
      for (final log in await _store.listLogs()) {
        for (final e in await _store.load(log.name)) {
          if (e.aiPending) pending.add((log.name, e));
        }
      }
      if (pending.isEmpty || !await Connectivity.isOnline()) return 0;
      var done = 0;
      for (final (name, e) in pending) {
        final file = File(e.photoPath);
        if (e.photoPath.isEmpty || !file.existsSync()) {
          await _store.replace(name, e, e.copyWith(aiPending: false)); // photo gone: stop waiting
          continue;
        }
        final small = await TextOcr().downscale(e.photoPath, e.photoWidth, e.photoHeight, maxSide: 1600);
        final img = File(small ?? e.photoPath);
        final res = await _reader.read(
          imageBytes: await img.readAsBytes(),
          mimeType: img.path.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg',
        );
        if (small != null) {
          try {
            await img.delete();
          } catch (_) {}
        }
        if (res.error == 'network' || res.error == 'quota' || res.error == 'bad_key' || res.error == 'no_key') {
          break; // still offline / out of quota: keep the rest pending
        }
        if (res.info != null) {
          await _store.replace(name, e, merge(e, res));
          done++;
        }
      }
      return done;
    } finally {
      _running = false;
    }
  }
}
