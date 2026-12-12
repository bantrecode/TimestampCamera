import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../../app/providers.dart';
import '../../../l10n/app_localizations.dart';
import '../../../app/router.dart';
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
    setState(() => _scanning = true);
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
  }

  Future<void> _add() async {
    final l = AppLocalizations.of(context)!;
    final r = widget.args.record;
    final serial = _serial.text.trim();
    final dup =
        serial.isNotEmpty &&
        _entries.any((e) => e.serial.toLowerCase() == serial.toLowerCase());
    final mac = DeviceInfoParser.normalizeMac(_mac.text);
    final list = await _store.add(
      _logName,
      DeviceEntry(
        takenAt: r.takenAt,
        serial: serial,
        mac: mac.isEmpty ? _mac.text.trim() : mac,
        model: _model.text.trim(),
        note: _note.text.trim(),
        latitude: r.latitude,
        longitude: r.longitude,
        address: r.address ?? '',
        photoName: p.basename(r.path),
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

  Widget _field(TextEditingController c, String label) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: c,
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
        actions: [IconButton(icon: const Icon(Icons.folder_open), tooltip: l.deviceLogs, onPressed: () => context.push(AppRoutes.deviceLogs))],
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
                if (empty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(l.scanNothing),
                  ),
                _field(_serial, l.serialNumber),
                _field(_mac, l.macAddress),
                _field(_model, l.deviceModel),
                _field(_note, l.noteLabel),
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
