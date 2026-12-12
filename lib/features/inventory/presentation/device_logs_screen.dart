import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../../l10n/app_localizations.dart';
import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../data/device_log_store.dart';
import '../data/inventory_pdf_builder.dart';

/// Lists every project's device log (one Excel file each): share or delete.
class DeviceLogsScreen extends ConsumerStatefulWidget {
  const DeviceLogsScreen({super.key});

  @override
  ConsumerState<DeviceLogsScreen> createState() => _DeviceLogsScreenState();
}

class _DeviceLogsScreenState extends ConsumerState<DeviceLogsScreen> {
  final _store = DeviceLogStore();
  late Future<List<DeviceLogInfo>> _logs = _store.listLogs();

  void _reload() {
    setState(() {
      _logs = _store.listLogs();
    });
  }

  Future<void> _share(DeviceLogInfo log) async {
    final l = AppLocalizations.of(context)!;
    final file = await _store.exportXlsx(log.name, [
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

  Future<void> _pdf(DeviceLogInfo log) async {
    final l = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    messenger.showSnackBar(SnackBar(content: Text(l.pdfGenerating), duration: const Duration(seconds: 60)));
    try {
      final entries = await _store.load(log.name);
      final photos = ref.read(photosProvider).value ?? const [];
      final paths = {for (final r in photos) p.basename(r.path): r.path};
      final generated = DateFormat.yMd(locale).add_Hms().format(DateTime.now());
      final path = await const InventoryPdfBuilder().build(
        projectName: log.name,
        entries: entries,
        photoPaths: paths,
        labels: InventoryPdfLabels(
          title: l.inventoryReportTitle,
          generatedAt: l.pdfGeneratedAt(generated),
          totalDevices: l.devicesCount(entries.length),
          pageOf: (page, total) => l.pdfPageOf(page, total),
          index: l.colIndex,
          time: l.colTime,
          serial: l.serialNumber,
          mac: l.macAddress,
          model: l.deviceModel,
          note: l.noteLabel,
          address: l.colAddress,
          coordinates: l.fieldCoordinates,
          noPhoto: l.noPhotoFile,
        ),
      );
      messenger.hideCurrentSnackBar();
      await SharePlus.instance.share(ShareParams(files: [XFile(path, mimeType: 'application/pdf')]));
    } catch (_) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(content: Text(l.pdfFailed)));
    }
  }

  Future<void> _delete(DeviceLogInfo log) async {
    final l = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.deleteLogTitle(log.name)),
        content: Text(l.deleteLogBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l.delete)),
        ],
      ),
    );
    if (ok != true) return;
    await _store.deleteLog(log.name);
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final fmt = DateFormat.yMd(Localizations.localeOf(context).toString()).add_Hm();
    return Scaffold(
      appBar: AppBar(title: Text(l.deviceLogs)),
      body: FutureBuilder<List<DeviceLogInfo>>(
        future: _logs,
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final logs = snap.data!;
          if (logs.isEmpty) {
            final cs = Theme.of(context).colorScheme;
            return Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.table_chart_outlined, size: 72, color: cs.outline),
                  const SizedBox(height: 16),
                  Text(l.noDeviceLogs, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
                ]),
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: logs.length,
            itemBuilder: (_, i) {
              final log = logs[i];
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => context.push(AppRoutes.deviceLogDetail, extra: log.name).then((_) => _reload()),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 6, 6),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        const Icon(Icons.table_chart_outlined, color: Colors.green),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${log.name}.xlsx', style: Theme.of(context).textTheme.titleMedium, overflow: TextOverflow.ellipsis),
                            Text('${l.rowsCount(log.rows)}  ·  ${fmt.format(log.modified)}', style: Theme.of(context).textTheme.bodySmall),
                          ]),
                        ),
                        const Icon(Icons.chevron_right),
                      ]),
                      Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                        IconButton(icon: const Icon(Icons.share), tooltip: l.shareExcel, onPressed: log.rows == 0 ? null : () => _share(log)),
                        IconButton(icon: const Icon(Icons.picture_as_pdf_outlined), tooltip: l.exportInventoryPdf, onPressed: log.rows == 0 ? null : () => _pdf(log)),
                        IconButton(icon: const Icon(Icons.delete_outline), tooltip: l.delete, onPressed: () => _delete(log)),
                      ]),
                    ]),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
