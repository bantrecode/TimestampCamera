import '../data/pdf_report_builder.dart';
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

  Future<void> _exportPdf(List<PhotoRecord> all) async {
    final l = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final photos = (all.where((r) => _selected.contains(r.id) && !r.isVideo).toList()..sort((a, b) => a.takenAt.compareTo(b.takenAt)));
    if (photos.isEmpty) {
      messenger.showSnackBar(SnackBar(content: Text(l.pdfNoPhotos)));
      return;
    }
    messenger.showSnackBar(SnackBar(content: Text(l.pdfGenerating), duration: const Duration(seconds: 30)));
    try {
      final generated = DateFormat.yMd(Localizations.localeOf(context).toLanguageTag()).add_Hms().format(DateTime.now());
      final path = await const PdfReportBuilder().build(
        photos,
        PdfReportLabels(
          title: l.pdfReportTitle,
          generatedAt: l.pdfGeneratedAt(generated),
          pageOf: (page, total) => l.pdfPageOf(page, total),
          dateTime: l.fieldDateTime,
          address: l.fieldAddress,
          coordinates: l.fieldCoordinates,
          note: l.fieldNote,
          size: l.sizeLabel,
          sha256: l.sha256Label,
          noLocation: l.noLocation,
        ),
      );
      messenger.hideCurrentSnackBar();
      await SharePlus.instance.share(ShareParams(files: [XFile(path, mimeType: 'application/pdf')]));
    } catch (_) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(content: Text(l.pdfFailed)));
    }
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
      if (r.thumbPath != null) await storage.deleteFile(r.thumbPath!);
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
            IconButton(tooltip: l.exportPdf, icon: const Icon(Icons.picture_as_pdf_outlined), onPressed: () => _exportPdf(all)),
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
                    ? Center(
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.photo_library_outlined, size: 72, color: Theme.of(context).colorScheme.outline),
                          const SizedBox(height: 12),
                          Text(l.noPhotos),
                        ]),
                      )
                    : CustomScrollView(slivers: [
                        for (final group in _groupByDay(shown)) ...[
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                              child: Text(fmt.format(group.$1), style: Theme.of(context).textTheme.titleSmall),
                            ),
                          ),
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            sliver: SliverGrid.builder(
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 4, crossAxisSpacing: 4),
                              itemCount: group.$2.length,
                              itemBuilder: (context, i) => _tile(context, group.$2[i], selecting),
                            ),
                          ),
                        ],
                        const SliverToBoxAdapter(child: SizedBox(height: 24)),
                      ]),
          ),
        ],
      ),
    );
  }

  /// Photos are already newest-first; keep that order within and across days.
  List<(DateTime, List<PhotoRecord>)> _groupByDay(List<PhotoRecord> items) {
    final groups = <(DateTime, List<PhotoRecord>)>[];
    for (final r in items) {
      final day = DateTime(r.takenAt.year, r.takenAt.month, r.takenAt.day);
      if (groups.isNotEmpty && groups.last.$1 == day) {
        groups.last.$2.add(r);
      } else {
        groups.add((day, [r]));
      }
    }
    return groups;
  }

  Widget _tile(BuildContext context, PhotoRecord r, bool selecting) {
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
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Stack(fit: StackFit.expand, children: [
          Image.file(File(r.isVideo && r.thumbPath != null ? r.thumbPath! : r.path), fit: BoxFit.cover, cacheWidth: 360, errorBuilder: (_, _, _) => const ColoredBox(color: Colors.black12, child: Icon(Icons.broken_image))),
          if (r.isVideo)
            Positioned(
              left: 6,
              bottom: 6,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.play_circle_fill, color: Colors.white, size: 20),
                const SizedBox(width: 3),
                Text(_duration(r.durationMs), style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700, shadows: [Shadow(blurRadius: 4)])),
              ]),
            ),
          if (isSel) ColoredBox(color: Colors.black45, child: Icon(Icons.check_circle, color: Theme.of(context).colorScheme.primary, size: 32)),
        ]),
      ),
    );
  }
}

String _duration(int ms) {
  final s = (ms / 1000).round();
  return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
}
