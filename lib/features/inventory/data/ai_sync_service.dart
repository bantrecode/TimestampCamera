import 'dart:io';

import '../../../core/network/connectivity.dart';
import '../domain/device_entry.dart';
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
    String pick(String old, String ai) => ai.isEmpty ? old : (old.isEmpty || r.confident ? ai : old);
    return e.copyWith(
      serial: pick(e.serial, i.serial),
      mac: pick(e.mac, i.mac),
      model: pick(e.model, i.model),
      aiPending: false,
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
