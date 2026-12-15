import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../../app/providers.dart';
import '../../../l10n/app_localizations.dart';
import '../../../app/router.dart';
import '../../../core/network/connectivity.dart';
import '../data/ai_label_reader.dart';
import '../data/ai_sync_service.dart';
import '../data/device_log_store.dart';
import '../data/text_ocr.dart';
import '../domain/device_entry.dart';
import '../domain/device_info_parser.dart';

/// Reads serial / MAC / model off a photographed label, lets the user correct
/// them, then appends a row to the project's Excel log.
class ScanInfoScreen extends ConsumerStatefulWidget {
  const ScanInfoScreen({super.key, required this.args});
  final ScanArgs args;

  @override
  ConsumerState<ScanInfoScreen> createState() => _ScanInfoScreenState();
}

class _ScanInfoScreenState extends ConsumerState<ScanInfoScreen> {
  final _serial = TextEditingController();
  final _mac = TextEditingController();
  final _model = TextEditingController();
  final _note = TextEditingController();
  final _store = DeviceLogStore();

  bool _scanning = true;
  bool _scanned = false;
  bool _aiBusy = false;
  bool _aiDone = false; // AI confirmed this scan
  bool _aiOffline = false; // wanted AI but there is no connection
  String _raw = '';
  int _rows = 0;
  List<DeviceEntry> _entries = const [];

  /// The log is named after the watermark's project name, so each project keeps its own file.
  String get _logName => ref.read(watermarkProvider).projectName;

  @override
  void initState() {
    super.initState();
    _note.text = ref.read(watermarkProvider).note;
    _scan();
  }

  @override
  void dispose() {
    _serial.dispose();
    _mac.dispose();
    _model.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    setState(() {
      _scanning = true;
      _aiDone = false;
      _aiOffline = false;
    });
    final r = widget.args.record;
    // The unstamped original has no watermark text to confuse the parser.
    final orig = r.originalPath;
    final path = (orig != null && File(orig).existsSync()) ? orig : r.path;
    String text = '';
    var codes = <String>[];
    try {
      final res = await TextOcr().recognize(
        path,
        width: r.width,
        height: r.height,
      );
      text = res.text;
      codes = res.barcodes;
    } catch (_) {
      // OCR unavailable: the user can still type the values.
    }
    final info = DeviceInfoParser.withBarcodes(
      DeviceInfoParser.parse(text),
      codes,
      ocrText: text,
    );
    _entries = await _store.load(_logName);
    if (!mounted) return;
    setState(() {
      _raw = codes.isEmpty
          ? text
          : "$text\n--- barcode ---\n${codes.join("\n")}";
      _scanning = false;
      _scanned = true;
      _rows = _entries.length;
      _serial.text = info.serial;
      _mac.text = info.mac;
      _model.text = info.model;
    });
    // A saved key means AI is on: run it right after the on-device scan.
    unawaited(_aiVerify(auto: true));
  }

  /// The unstamped original when it exists, else the stamped photo.
  String _sourcePath() {
    final r = widget.args.record;
    final orig = r.originalPath;
    return (orig != null && File(orig).existsSync()) ? orig : r.path;
  }

  Future<String?> _askKey() async {
    final l = AppLocalizations.of(context)!;
    final c = TextEditingController(text: await AiLabelReader.loadKey());
    if (!mounted) return null;
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.aiKeyTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l.aiKeyPrivacy, style: Theme.of(ctx).textTheme.bodySmall),
            const SizedBox(height: 12),
            TextField(
              controller: c,
              obscureText: true,
              decoration: InputDecoration(
                hintText: l.aiKeyHint,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: Text(l.save)),
        ],
      ),
    );
    c.dispose();
    if (saved == null) return null;
    await AiLabelReader.saveKey(saved);
    return saved;
  }

  /// Asks Gemini (text first, photo only if unclear) and fills the fields.
  /// [auto] runs silently after a scan when a key is saved: no key prompt and no
  /// error toast for offline/parse problems (the on-device result stays).
  Future<void> _aiVerify({bool auto = false}) async {
    final l = AppLocalizations.of(context)!;
    if ((await AiLabelReader.loadKey()).isEmpty) {
      if (auto) return;
      final k = await _askKey();
      if (k == null || k.isEmpty) return;
    }
    if (!mounted) return;
    if (!await Connectivity.isOnline()) {
      if (!mounted) return;
      setState(() => _aiOffline = true);
      if (!auto) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.aiOffline)));
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _aiBusy = true;
      _aiOffline = false;
    });
    // Step 1: text only (cheap, private). Step 2: add the photo only when the
    // text answer is incomplete or the model is not sure.
    var res = const AiReadResult(error: 'parse');
    if (_raw.trim().isNotEmpty) {
      res = await AiLabelReader().read(ocrHint: _raw);
    }
    final textInfo = res.info;
    final clear = res.error == null &&
        res.confident &&
        textInfo != null &&
        textInfo.serial.isNotEmpty &&
        textInfo.model.isNotEmpty;
    final needImage = !clear && res.error != 'no_key' && res.error != 'bad_key' && res.error != 'quota';
    if (needImage) {
      final textFallback = textInfo;
      final r = widget.args.record;
      final orig = r.originalPath;
      final path = (orig != null && File(orig).existsSync()) ? orig : r.path;
      final small = await TextOcr().downscale(path, r.width, r.height, maxSide: 1600);
      final file = File(small ?? path);
      final bytes = await file.readAsBytes();
      final mime = file.path.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg';
      res = await AiLabelReader().read(imageBytes: bytes, mimeType: mime, ocrHint: _raw);
      if (res.info == null && textFallback != null) res = AiReadResult(info: textFallback);
      if (small != null) {
        try {
          await file.delete();
        } catch (_) {}
      }
    }
    if (!mounted) return;
    final info = res.info;
    setState(() {
      _aiBusy = false;
      _aiDone = info != null;
      _aiOffline = res.error == 'network';
      if (info != null) {
        final m = AiSyncService.mergeInfo(
          DeviceInfo(serial: _serial.text.trim(), mac: _mac.text.trim(), model: _model.text.trim()),
          info,
          res.confident,
        );
        _serial.text = m.serial;
        _mac.text = m.mac;
        _model.text = m.model;
      }
    });
    final msg = switch (res.error) {
      null => l.aiDone,
      'no_key' || 'bad_key' => l.aiErrKey,
      'quota' => l.aiErrQuota,
      'parse' => l.aiErrParse,
      _ => l.aiErrNetwork,
    };
    final quiet = auto && (res.error == 'network' || res.error == 'parse' || res.error == 'quota');
    if (!quiet) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    if (res.error == 'bad_key' && !auto) await _askKey();
  }

  Future<void> _add() async {
    final l = AppLocalizations.of(context)!;
    final r = widget.args.record;
    final serial = _serial.text.trim();
    final dup =
        serial.isNotEmpty &&
        _entries.any((e) => e.serial.toLowerCase() == serial.toLowerCase());
    final macText = _mac.text.trim();
    final single = DeviceInfoParser.normalizeMac(macText);
    final mac = single.isNotEmpty ? single : macText;
    final hasKey = (await AiLabelReader.loadKey()).isNotEmpty;
    final list = await _store.add(
      _logName,
      DeviceEntry(
        takenAt: r.takenAt,
        serial: serial,
        mac: mac,
        model: _model.text.trim(),
        note: _note.text.trim(),
        latitude: r.latitude,
        longitude: r.longitude,
        address: r.address ?? '',
        photoName: p.basename(r.path),
        photoPath: _sourcePath(),
        photoWidth: r.width,
        photoHeight: r.height,
        aiPending: hasKey && !_aiDone,
      ),
    );
    if (!mounted) return;
    setState(() {
      _entries = list;
      _rows = list.length;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${l.addedToExcel(list.length)}${dup ? '\n${l.duplicateSerial}' : ''}',
        ),
      ),
    );
    unawaited(AiSyncService().run()); // also catches up older offline rows
    if (widget.args.continuous) context.pop();
  }

  Future<void> _share() async {
    final l = AppLocalizations.of(context)!;
    final file = await _store.exportXlsx(_logName, [
      l.colIndex,
      l.colTime,
      l.serialNumber,
      l.macAddress,
      l.deviceModel,
      l.noteLabel,
      l.colLatitude,
      l.colLongitude,
      l.colAddress,
      l.colPhoto,
    ]);
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
  }

  Widget _field(TextEditingController c, String label, {int lines = 1}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: c,
      minLines: 1,
      maxLines: lines,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final empty =
        _scanned &&
        _serial.text.isEmpty &&
        _mac.text.isEmpty &&
        _model.text.isEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.scanInfo),
        actions: [IconButton(icon: const Icon(Icons.key), tooltip: l.aiKeyTitle, onPressed: _askKey), IconButton(icon: const Icon(Icons.folder_open), tooltip: l.deviceLogs, onPressed: () => context.push(AppRoutes.deviceLogs))],
      ),
      body: _scanning
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(l.scanning),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    height: 180,
                    child: Image.file(
                      File(widget.args.record.path),
                      fit: BoxFit.cover,
                      cacheWidth: 800,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (_aiOffline)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(children: [
                      const Icon(Icons.cloud_off, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(l.aiOffline)),
                    ]),
                  ),
                if (empty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(l.scanNothing),
                  ),
                _field(_serial, l.serialNumber),
                _field(_mac, l.macAddress, lines: 4),
                _field(_model, l.deviceModel),
                _field(_note, l.noteLabel),
                OutlinedButton.icon(
                  onPressed: _aiBusy ? null : _aiVerify,
                  icon: _aiBusy
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.auto_awesome),
                  label: Text(l.aiVerify),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: _add,
                  icon: const Icon(Icons.table_chart_outlined),
                  label: Text(
                    widget.args.continuous ? l.addAndNext : l.addToExcel,
                  ),
                ),
                if (widget.args.continuous)
                  TextButton(
                    onPressed: () => context.pop(),
                    child: Text(l.skipScan),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _rows == 0 ? null : _share,
                        icon: const Icon(Icons.share),
                        label: Text(l.shareExcel),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _scan,
                      icon: const Icon(Icons.refresh),
                      label: Text(l.rescan),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  l.excelFileHint(
                    '${DeviceLogStore.safeName(_logName)}.xlsx',
                    _rows,
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (_entries.isNotEmpty)
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text('${l.loggedRows} (${_entries.length})'),
                    children: [
                      for (var i = _entries.length - 1; i >= 0; i--)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            [
                              _entries[i].serial,
                              _entries[i].mac,
                              _entries[i].model,
                            ].where((s) => s.isNotEmpty).join('  ·  '),
                          ),
                          subtitle: Text(_entries[i].photoName),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              final list = await _store.removeAt(_logName, i);
                              if (!mounted) return;
                              setState(() {
                                _entries = list;
                                _rows = list.length;
                              });
                            },
                          ),
                        ),
                    ],
                  ),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text(l.rawText),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: SelectableText(_raw.isEmpty ? '—' : _raw),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}
