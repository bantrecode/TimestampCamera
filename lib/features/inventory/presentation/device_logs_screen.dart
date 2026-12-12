import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../l10n/app_localizations.dart';
import '../data/device_log_store.dart';

/// Lists every project's device log (one Excel file each): share or delete.
class DeviceLogsScreen extends StatefulWidget {
  const DeviceLogsScreen({super.key});

  @override
  State<DeviceLogsScreen> createState() => _DeviceLogsScreenState();
}

class _DeviceLogsScreenState extends State<DeviceLogsScreen> {
  final _store = DeviceLogStore();
  late Future<List<DeviceLogInfo>> _logs = _store.listLogs();

  void _reload() => setState(() => _logs = _store.listLogs());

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
          if (logs.isEmpty) return Center(child: Text(l.noDeviceLogs));
          return ListView.separated(
            itemCount: logs.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, i) {
              final log = logs[i];
              return ListTile(
                leading: const Icon(Icons.table_chart_outlined),
                title: Text('${log.name}.xlsx'),
                subtitle: Text('${l.rowsCount(log.rows)}  ·  ${fmt.format(log.modified)}'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(icon: const Icon(Icons.share), tooltip: l.shareExcel, onPressed: log.rows == 0 ? null : () => _share(log)),
                  IconButton(icon: const Icon(Icons.delete_outline), tooltip: l.delete, onPressed: () => _delete(log)),
                ]),
              );
            },
          );
        },
      ),
    );
  }
}
