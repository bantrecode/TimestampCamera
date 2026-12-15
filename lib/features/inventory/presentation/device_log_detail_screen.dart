import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../l10n/app_localizations.dart';
import '../data/device_log_store.dart';
import '../domain/device_entry.dart';

/// Shows the rows of one device log (the content of its Excel file) as cards.
class DeviceLogDetailScreen extends StatefulWidget {
  const DeviceLogDetailScreen({required this.name, super.key});

  final String name;

  @override
  State<DeviceLogDetailScreen> createState() => _DeviceLogDetailScreenState();
}

class _DeviceLogDetailScreenState extends State<DeviceLogDetailScreen> {
  final _store = DeviceLogStore();
  late Future<List<DeviceEntry>> _entries = _store.load(widget.name);

  Future<void> _remove(int index) async {
    await _store.removeAt(widget.name, index);
    setState(() {
      _entries = _store.load(widget.name);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final fmt = DateFormat.yMd(Localizations.localeOf(context).toString()).add_Hms();
    return Scaffold(
      appBar: AppBar(title: Text('${widget.name}.xlsx')),
      body: FutureBuilder<List<DeviceEntry>>(
        future: _entries,
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final entries = snap.data!;
          if (entries.isEmpty) {
            return Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(l.noDeviceLogs, textAlign: TextAlign.center)));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: entries.length,
            itemBuilder: (_, i) => _EntryCard(
              index: i + 1,
              entry: entries[i],
              time: fmt.format(entries[i].takenAt),
              onDelete: () => _remove(i),
            ),
          );
        },
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({required this.index, required this.entry, required this.time, required this.onDelete});

  final int index;
  final DeviceEntry entry;
  final String time;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final coords = (entry.latitude != null && entry.longitude != null)
        ? '${entry.latitude!.toStringAsFixed(6)}, ${entry.longitude!.toStringAsFixed(6)}'
        : '';
    final fields = <(String, String)>[
      (l.serialNumber, entry.serial),
      (l.macAddress, entry.mac),
      (l.deviceModel, entry.model),
      (l.noteLabel, entry.note),
      (l.colAddress, entry.address),
      (l.fieldCoordinates, coords),
    ].where((f) => f.$2.isNotEmpty).toList();
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              CircleAvatar(radius: 14, child: Text('$index', style: const TextStyle(fontSize: 12))),
              const SizedBox(width: 10),
              Expanded(child: Text(time, style: theme.textTheme.titleSmall)),
              IconButton(icon: const Icon(Icons.delete_outline), tooltip: l.delete, onPressed: onDelete),
            ]),
            if (entry.aiPending)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(children: [
                  Icon(Icons.cloud_off, size: 16, color: theme.colorScheme.outline),
                  const SizedBox(width: 6),
                  Text(l.aiPendingChip, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
                ]),
              ),
            for (final f in fields)
              Padding(
                padding: const EdgeInsets.only(top: 6, right: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 96, child: Text(f.$1, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline))),
                    Expanded(child: SelectableText(f.$2, style: theme.textTheme.bodyMedium)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
