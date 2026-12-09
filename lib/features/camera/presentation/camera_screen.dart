import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../l10n/app_localizations.dart';
import '../../location/domain/entities/location_info.dart';
import '../../watermark/domain/usecases/build_watermark_lines.dart';
import '../../watermark/presentation/watermark_overlay.dart';
import '../domain/entities/camera_entities.dart';
import 'camera_view_model.dart';
import 'failure_text.dart';
import 'widgets/camera_controls.dart';
import 'widgets/camera_preview.dart';

final _clockProvider = StreamProvider.autoDispose<DateTime>(
  (ref) => Stream.periodic(const Duration(seconds: 1), (_) => DateTime.now()),
);

class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({super.key});

  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen> with WidgetsBindingObserver {
  double _baseZoom = 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(cameraViewModelProvider.notifier).start());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final vm = ref.read(cameraViewModelProvider.notifier);
    if (state == AppLifecycleState.resumed) vm.start();
    if (state == AppLifecycleState.paused) vm.stop();
  }

  Future<void> _openAndRestart(String path) async {
    await context.push(path);
    if (mounted) await ref.read(cameraViewModelProvider.notifier).start();
  }

  Future<void> _shoot() async {
    final l = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final vm = ref.read(cameraViewModelProvider.notifier);
    final r = await vm.capture(noLocationText: l.noLocation, locale: locale);
    if (!mounted || r == null) return;
    r.when(
      ok: (report) => context.push(AppRoutes.view, extra: ViewArgs(record: report.outcome.record, blurry: report.outcome.blurry, lowLight: report.outcome.lowLight, justCaptured: true, saved: report.saved)),
      err: (f) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(failureText(l, f)))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final ui = ref.watch(cameraViewModelProvider);
    final settings = ref.watch(settingsProvider);
    final vm = ref.read(cameraViewModelProvider.notifier);

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: switch (ui.phase) {
          CameraPhase.permissionDenied => _Message(
              text: l.cameraPermissionNeeded,
              action: l.openSettings,
              onAction: openAppSettings,
              secondary: l.retry,
              onSecondary: vm.start,
            ),
          CameraPhase.error => _Message(
              text: failureText(l, ui.failure),
              action: l.retry,
              onAction: vm.start,
            ),
          CameraPhase.initializing => const Center(child: CircularProgressIndicator()),
          CameraPhase.ready => _buildReady(context, l, ui, settings, vm),
        },
      ),
    );
  }

  Widget _buildReady(BuildContext context, AppLocalizations l, CameraUiState ui, dynamic settings, CameraViewModel vm) {
    final latest = ref.watch(photosProvider).value?.firstOrNull;
    final motion = ref.watch(motionStreamProvider).value;
    final steady = motion == null || motion < 0.35;
    final aspect = CameraPreviewTexture.aspectOf(ui.status);

    return Column(
      children: [
        // Top bar
        SizedBox(
          height: 56,
          child: Row(
            children: [
              FlashButton(mode: ui.flash, onTap: vm.cycleFlash, tooltip: l.flash),
              IconButton(
                tooltip: l.grid,
                color: settings.grid ? Colors.amber : Colors.white,
                icon: const Icon(Icons.grid_on),
                onPressed: () => ref.read(settingsProvider.notifier).update((s) => s.copyWith(grid: !s.grid)),
              ),
              const Spacer(),
              StabilityIndicator(steady: steady, steadyLabel: l.steady, holdLabel: l.holdSteady),
              const Spacer(),
              IconButton(
                tooltip: l.lockFocus,
                color: ui.focusLocked ? Colors.redAccent : Colors.white,
                icon: Icon(ui.focusLocked ? Icons.lock : Icons.lock_open),
                onPressed: vm.toggleFocusLock,
              ),
              IconButton(tooltip: l.settings, color: Colors.white, icon: const Icon(Icons.settings), onPressed: () => _openAndRestart(AppRoutes.settings)),
            ],
          ),
        ),
        // Preview (honest 4:3 area; the saved photo has the same framing)
        Expanded(
          child: Center(
            child: LayoutBuilder(builder: (context, c) {
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onScaleStart: (_) => _baseZoom = ui.status.zoom,
                onScaleUpdate: (d) {
                  if (d.pointerCount >= 2) vm.setZoom(_baseZoom * d.scale);
                },
                onTapUp: (d) {
                  final box = context.findRenderObject() as RenderBox;
                  final size = box.size;
                  final fit = _fittedSize(size, aspect);
                  final dx = (size.width - fit.width) / 2;
                  final dy = (size.height - fit.height) / 2;
                  final x = (d.localPosition.dx - dx) / fit.width;
                  final y = (d.localPosition.dy - dy) / fit.height;
                  if (x >= 0 && x <= 1 && y >= 0 && y <= 1) vm.focusAt(Offset(x, y));
                },
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CameraPreviewTexture(
                      status: ui.status,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (settings.grid) const GridLines(),
                          if (settings.watermarkEnabled) _LiveWatermark(),
                          if (ui.focusPoint != null)
                            Align(
                              alignment: Alignment(ui.focusPoint!.dx * 2 - 1, ui.focusPoint!.dy * 2 - 1),
                              child: FocusReticle(locked: ui.focusLocked),
                            ),
                        ],
                      ),
                    ),
                    if (ui.status.maxEv > ui.status.minEv)
                      Positioned(
                        right: 0,
                        top: 40,
                        bottom: 40,
                        child: RotatedBox(
                          quarterTurns: 3,
                          child: SizedBox(
                            width: 200,
                            child: Slider(
                              min: ui.status.minEv,
                              max: ui.status.maxEv,
                              value: ui.ev.clamp(ui.status.minEv, ui.status.maxEv),
                              onChanged: vm.setEv,
                            ),
                          ),
                        ),
                      ),
                    Positioned(bottom: 8, child: ZoomButtons(status: ui.status, onZoom: vm.setZoom)),
                  ],
                ),
              );
            }),
          ),
        ),
        // Bottom bar
        SizedBox(
          height: 110,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              InkWell(
                onTap: () => _openAndRestart(AppRoutes.gallery),
                child: Semantics(
                  label: l.gallery,
                  child: Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.white54),
                      borderRadius: BorderRadius.circular(10),
                      color: Colors.white10,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: latest == null
                        ? const Icon(Icons.photo_library, color: Colors.white)
                        : Image.file(File(latest.path), fit: BoxFit.cover, cacheWidth: 160, errorBuilder: (_, _, _) => const Icon(Icons.broken_image, color: Colors.white)),
                  ),
                ),
              ),
              ShutterButton(onTap: _shoot, busy: ui.capturing, label: l.shutter),
              IconButton(
                tooltip: l.flipCamera,
                iconSize: 32,
                color: Colors.white,
                icon: const Icon(Icons.cameraswitch),
                onPressed: ui.lenses.any((x) => x.type == LensType.front) ? vm.flipCamera : null,
              ),
            ],
          ),
        ),
      ],
    );
  }

  static Size _fittedSize(Size box, double aspect) {
    var w = box.width;
    var h = w / aspect;
    if (h > box.height) {
      h = box.height;
      w = h * aspect;
    }
    return Size(w, h);
  }
}

/// Live overlay driven by the same config and text builder as the final photo.
class _LiveWatermark extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context)!;
    final config = ref.watch(watermarkProvider);
    final now = ref.watch(_clockProvider).value ?? DateTime.now();
    final loc = ref.watch(locationStreamProvider).value;
    final heading = ref.watch(headingStreamProvider).value;
    final address = ref.watch(_addressProvider(loc?.info));
    final lines = BuildWatermarkLines.build(
      config,
      WatermarkData(
        time: now,
        location: loc?.info,
        address: address.value,
        headingDegrees: heading,
        noLocationText: l.noLocation,
        locale: Localizations.localeOf(context).toLanguageTag(),
      ),
    );
    return WatermarkOverlay(config: config, lines: lines);
  }
}

final _addressProvider = FutureProvider.autoDispose.family<String?, LocationInfo?>((ref, loc) async {
  if (loc == null) return null;
  return ref.watch(addressRepositoryProvider).addressFor(loc.latitude, loc.longitude);
});

class _Message extends StatelessWidget {
  const _Message({required this.text, required this.action, required this.onAction, this.secondary, this.onSecondary});
  final String text;
  final String action;
  final VoidCallback onAction;
  final String? secondary;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.no_photography, color: Colors.white54, size: 64),
            const SizedBox(height: 16),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 16)),
            const SizedBox(height: 24),
            FilledButton(onPressed: onAction, child: Text(action)),
            if (secondary != null) TextButton(onPressed: onSecondary, child: Text(secondary!)),
          ]),
        ),
      );
}
