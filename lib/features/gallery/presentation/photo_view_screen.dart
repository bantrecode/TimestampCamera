import 'dart:io';

import 'package:flutter/services.dart';

import 'package:path/path.dart' as p;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../core/utils/file_names.dart';
import '../../../l10n/app_localizations.dart';
import '../../camera/presentation/failure_text.dart';
import '../domain/entities/photo_record.dart';
import 'video_player_box.dart';

/// Shows one photo: right after capture (retake) or from the gallery.
class PhotoViewScreen extends ConsumerStatefulWidget {
  const PhotoViewScreen({super.key, required this.args});
  final ViewArgs args;

  @override
  ConsumerState<PhotoViewScreen> createState() => _PhotoViewScreenState();
}

class _PhotoViewScreenState extends ConsumerState<PhotoViewScreen> {
  late bool _saved = widget.args.saved;
  late PhotoRecord _record = widget.args.record;

  Future<void> _save() async {
    final l = AppLocalizations.of(context)!;
    final r = await ref.read(saveToGalleryProvider).call(_record.path);
    if (!mounted) return;
    final f = r.failureOrNull;
    setState(() => _saved = f == null);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(f == null ? l.savedToGallery : failureText(l, f))));
  }

  Future<void> _rename() async {
    final l = AppLocalizations.of(context)!;
    final controller = TextEditingController(text: p.basenameWithoutExtension(_record.path));
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.renameTitle),
        content: TextField(controller: controller, autofocus: true, decoration: InputDecoration(labelText: l.fileNameLabel)),
        actions: [
          TextButton(onPressed: () => c.pop(), child: Text(l.cancel)),
          FilledButton(onPressed: () => c.pop(controller.text), child: Text(l.save)),
        ],
      ),
    );
    controller.dispose();
    final clean = name == null ? null : FileNames.sanitizeUserName(name);
    if (clean == null || !mounted) return;
    try {
      final newPath = await ref.read(photoStorageProvider).rename(_record.path, clean);
      final updated = await ref.read(photoRepositoryProvider).updatePath(_record, newPath);
      if (!mounted) return;
      setState(() => _record = updated);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.renamed)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.renameFailed)));
    }
  }

  Future<void> _share() async {
    await SharePlus.instance.share(ShareParams(files: [XFile(_record.path)]));
  }

  Future<void> _delete() async {
    final l = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.deletePhotoTitle),
        content: Text(l.deletePhotoBody),
        actions: [
          TextButton(onPressed: () => c.pop(false), child: Text(l.cancel)),
          FilledButton(onPressed: () => c.pop(true), child: Text(l.delete)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final rec = _record;
    await ref.read(photoRepositoryProvider).delete(rec);
    await ref.read(photoStorageProvider).deleteFile(rec.path);
    if (rec.originalPath != null) await ref.read(photoStorageProvider).deleteFile(rec.originalPath!);
    if (rec.thumbPath != null) await ref.read(photoStorageProvider).deleteFile(rec.thumbPath!);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final a = widget.args;
    final rec = _record;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: Text(p.basename(_record.path), style: const TextStyle(fontSize: 15), overflow: TextOverflow.ellipsis)),
      body: Column(
        children: [
          if (a.blurry) _Banner(icon: Icons.blur_on, text: l.blurWarning, color: Colors.orange, action: a.justCaptured ? l.retake : null, onAction: () => _retakeDelete()),
          if (a.lowLight) _Banner(icon: Icons.light_mode, text: l.lowLightWarning, color: Colors.amber),
          Expanded(
            child: rec.isVideo
                ? VideoPlayerBox(path: rec.path)
                : InteractiveViewer(
              maxScale: 6,
              child: Center(child: Image.file(File(rec.path), fit: BoxFit.contain, cacheWidth: 2048, errorBuilder: (_, _, _) => const Icon(Icons.broken_image, color: Colors.white54, size: 64))),
            ),
          ),
          GestureDetector(
            onLongPress: rec.sha256 == null
                ? null
                : () async {
                    await Clipboard.setData(ClipboardData(text: rec.sha256!));
                    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.hashCopied)));
                  },
            child: Container(
            color: Colors.black87,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            width: double.infinity,
            child: Text(
              [
                '${rec.width}×${rec.height}  ·  ${(rec.sizeBytes / 1048576).toStringAsFixed(1)} MB${rec.isVideo ? '  ·  ${_duration(rec.durationMs)}' : ''}',
                if (rec.address != null) rec.address!,
                if (rec.latitude != null) '${rec.latitude!.toStringAsFixed(5)}, ${rec.longitude!.toStringAsFixed(5)}' else l.noLocation,
                if (rec.isMockLocation) l.mockLocation,
                if (rec.sha256 != null) 'SHA-256: ${rec.sha256!.substring(0, 16)}…',
              ].join('\n'),
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          )),
          SafeArea(
            top: false,
            child: Container(
              color: Colors.black87,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Action(icon: _saved ? Icons.check_circle : Icons.download, label: _saved ? l.saved : l.save, onTap: _save),
                  _Action(icon: Icons.share, label: l.share, onTap: _share),
                  if (!rec.isVideo) _Action(icon: Icons.document_scanner_outlined, label: l.scanInfoShort, onTap: () => context.push(AppRoutes.scan, extra: ScanArgs(rec))),
                  _Action(icon: Icons.drive_file_rename_outline, label: l.rename, onTap: _rename),
                  _Action(icon: Icons.delete_outline, label: l.delete, onTap: _delete),
                  if (a.justCaptured) _Action(icon: Icons.camera_alt, label: l.retake, onTap: () => context.pop()),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _retakeDelete() async {
    final rec = _record;
    await ref.read(photoRepositoryProvider).delete(rec);
    await ref.read(photoStorageProvider).deleteFile(rec.path);
    if (rec.originalPath != null) await ref.read(photoStorageProvider).deleteFile(rec.originalPath!);
    if (rec.thumbPath != null) await ref.read(photoStorageProvider).deleteFile(rec.thumbPath!);
    if (mounted) context.pop();
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  // Expanded: every action gets an equal share of the bar, so any number of
  // actions and long labels wrap instead of running off the screen.
  Widget build(BuildContext context) => Expanded(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, color: Colors.white),
              const SizedBox(height: 2),
              Text(label, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 11, height: 1.15)),
            ]),
          ),
        ),
      );
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.text, required this.color, this.action, this.onAction});
  final IconData icon;
  final String text;
  final Color color;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: color.withValues(alpha: 0.2),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(color: color, fontSize: 13))),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
        ]),
      );
}

String _duration(int ms) {
  final s = (ms / 1000).round();
  return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
}
