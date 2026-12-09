import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/entities/photo_record.dart';

class GalleryScreen extends ConsumerStatefulWidget {
  const GalleryScreen({super.key});

  @override
  ConsumerState<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends ConsumerState<GalleryScreen> {
  DateTimeRange? _range;
  final _selected = <int>{};

  bool _inRange(PhotoRecord r) {
    final range = _range;
    if (range == null) return true;
    final end = range.end.add(const Duration(days: 1));
    return !r.takenAt.isBefore(range.start) && r.takenAt.isBefore(end);
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now,
      initialDateRange: _range,
    );
    if (picked != null) setState(() => _range = picked);
  }

  Future<void> _shareSelected(List<PhotoRecord> all) async {
    final files = all.where((r) => _selected.contains(r.id)).map((r) => XFile(r.path)).toList();
    if (files.isEmpty) return;
    await SharePlus.instance.share(ShareParams(files: files));
  }

  Future<void> _deleteSelected(List<PhotoRecord> all) async {
    final l = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.deletePhotosTitle(_selected.length)),
        content: Text(l.deletePhotoBody),
        actions: [
          TextButton(onPressed: () => c.pop(false), child: Text(l.cancel)),
          FilledButton(onPressed: () => c.pop(true), child: Text(l.delete)),
        ],
      ),
    );
    if (ok != true) return;
    final repo = ref.read(photoRepositoryProvider);
    final storage = ref.read(photoStorageProvider);
    for (final r in all.where((r) => _selected.contains(r.id))) {
      await repo.delete(r);
      await storage.deleteFile(r.path);
      if (r.originalPath != null) await storage.deleteFile(r.originalPath!);
    }
    setState(_selected.clear);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final photos = ref.watch(photosProvider);
    final all = photos.value ?? const <PhotoRecord>[];
    final shown = all.where(_inRange).toList();
    final selecting = _selected.isNotEmpty;
    final fmt = DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag());

    return Scaffold(
      appBar: AppBar(
        leading: selecting ? IconButton(icon: const Icon(Icons.close), onPressed: () => setState(_selected.clear)) : null,
        title: Text(selecting ? l.selectedCount(_selected.length) : l.gallery),
        actions: [
          if (selecting) ...[
            IconButton(tooltip: l.share, icon: const Icon(Icons.share), onPressed: () => _shareSelected(all)),
            IconButton(tooltip: l.delete, icon: const Icon(Icons.delete_outline), onPressed: () => _deleteSelected(all)),
          ] else
            IconButton(tooltip: l.filterByDate, icon: const Icon(Icons.date_range), onPressed: _pickRange),
        ],
      ),
      body: Column(
        children: [
          if (_range != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: InputChip(
                  label: Text('${fmt.format(_range!.start)} – ${fmt.format(_range!.end)}'),
                  onDeleted: () => setState(() => _range = null),
                ),
              ),
            ),
          Expanded(
            child: photos.isLoading
                ? const Center(child: CircularProgressIndicator())
                : shown.isEmpty
                    ? Center(child: Text(l.noPhotos))
                    : GridView.builder(
                        padding: const EdgeInsets.all(4),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 4, crossAxisSpacing: 4),
                        itemCount: shown.length,
                        itemBuilder: (context, i) {
                          final r = shown[i];
                          final isSel = _selected.contains(r.id);
                          return GestureDetector(
                            onLongPress: () => setState(() => _selected.add(r.id!)),
                            onTap: () {
                              if (selecting) {
                                setState(() => isSel ? _selected.remove(r.id) : _selected.add(r.id!));
                              } else {
                                context.push(AppRoutes.view, extra: ViewArgs(record: r, saved: true));
                              }
                            },
                            child: Stack(fit: StackFit.expand, children: [
                              Image.file(File(r.path), fit: BoxFit.cover, cacheWidth: 360, errorBuilder: (_, _, _) => const ColoredBox(color: Colors.black12, child: Icon(Icons.broken_image))),
                              if (isSel) ColoredBox(color: Colors.black45, child: Icon(Icons.check_circle, color: Theme.of(context).colorScheme.primary, size: 32)),
                            ]),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
