import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../core/utils/file_names.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/entities/app_settings.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final _prefix = TextEditingController(text: ref.read(settingsProvider).filePrefix);

  @override
  void dispose() {
    _prefix.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final scheme = Theme.of(context).colorScheme;

    Widget section(IconData icon, String title, List<Widget> children) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Row(children: [
                    Icon(icon, size: 20, color: scheme.primary),
                    const SizedBox(width: 8),
                    Text(title, style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700)),
                  ]),
                ),
                ...children,
              ]),
            ),
          ),
        );

    Widget segmented<T>(List<(T, String)> items, T current, void Function(T) onPick) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<T>(
              showSelectedIcon: false,
              segments: [for (final (v, label) in items) ButtonSegment(value: v, label: Text(label))],
              selected: {current},
              onSelectionChanged: (v) => onPick(v.first),
            ),
          ),
        );

    Widget label(String text, [String? sub]) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text, style: Theme.of(context).textTheme.bodyLarge),
            if (sub != null) Text(sub, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
          ]),
        );

    final example = FileNames.build(prefix: s.filePrefix, mode: s.fileNameMode, time: DateTime.now(), index: s.photoCounter + 1);

    return Scaffold(
      appBar: AppBar(title: Text(l.settings)),
      body: ListView(
        padding: const EdgeInsets.only(top: 4, bottom: 24),
        children: [
          section(Icons.photo_camera_outlined, l.sectionPhoto, [
            label(l.photoQuality),
            segmented<PhotoQuality>([(PhotoQuality.max, l.qualityMax), (PhotoQuality.balanced, l.qualityBalanced)], s.quality, (v) => n.update((x) => x.copyWith(quality: v))),
            label(l.photoFormat, l.formatHint),
            segmented<PhotoFormat>(const [(PhotoFormat.jpeg, 'JPEG'), (PhotoFormat.heic, 'HEIC')], s.format, (v) => n.update((x) => x.copyWith(format: v))),
            SwitchListTile(title: Text(l.extensions), subtitle: Text(l.extensionsHint), value: s.extensions, onChanged: (v) => n.update((x) => x.copyWith(extensions: v))),
            SwitchListTile(title: Text(l.grid), value: s.grid, onChanged: (v) => n.update((x) => x.copyWith(grid: v))),
            SwitchListTile(title: Text(l.touchToShoot), value: s.touchToShoot, onChanged: (v) => n.update((x) => x.copyWith(touchToShoot: v))),
            SwitchListTile(title: Text(l.shutterSound), value: s.shutterSound, onChanged: (v) => n.update((x) => x.copyWith(shutterSound: v))),
          ]),
          section(Icons.drive_file_rename_outline, l.sectionFileNaming, [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: TextField(
                controller: _prefix,
                maxLength: 24,
                decoration: InputDecoration(labelText: l.filePrefix, counterText: ''),
                onChanged: (v) => n.update((x) => x.copyWith(filePrefix: v.isEmpty ? 'TS' : v)),
              ),
            ),
            segmented<FileNameMode>([(FileNameMode.dateTime, l.nameModeDateTime), (FileNameMode.counter, l.nameModeCounter)], s.fileNameMode, (v) => n.update((x) => x.copyWith(fileNameMode: v))),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(l.exampleName('$example.jpg'), style: TextStyle(color: scheme.onSurfaceVariant)),
            ),
            ListTile(
              title: Text(l.resetCounter),
              subtitle: Text('#${s.photoCounter}'),
              trailing: const Icon(Icons.restart_alt),
              onTap: () => n.update((x) => x.copyWith(photoCounter: 0)),
            ),
          ]),
          section(Icons.blur_off_rounded, l.sectionAntiBlur, [
            label(l.burst, l.burstHint),
            segmented<BurstMode>([(BurstMode.off, l.burstOff), (BurstMode.auto, l.burstAuto), (BurstMode.on, l.burstOn)], s.burst, (v) => n.update((x) => x.copyWith(burst: v))),
            SwitchListTile(title: Text(l.captureWhenSteady), subtitle: Text(l.captureWhenSteadyHint), value: s.captureWhenSteady, onChanged: (v) => n.update((x) => x.copyWith(captureWhenSteady: v))),
          ]),
          section(Icons.branding_watermark_outlined, l.sectionWatermark, [
            SwitchListTile(title: Text(l.watermarkEnabled), value: s.watermarkEnabled, onChanged: (v) => n.update((x) => x.copyWith(watermarkEnabled: v))),
            ListTile(title: Text(l.editWatermark), trailing: const Icon(Icons.chevron_right), onTap: () => context.push(AppRoutes.watermark)),
            ListTile(title: Text(l.deviceLogs), trailing: const Icon(Icons.chevron_right), onTap: () => context.push(AppRoutes.deviceLogs)),
            SwitchListTile(title: Text(l.scanAfterCapture), value: s.scanAfterCapture, onChanged: (v) => n.update((x) => x.copyWith(scanAfterCapture: v))),
            SwitchListTile(title: Text(l.minimapOnline), subtitle: Text(l.minimapOnlineHint), value: s.minimapOnline, onChanged: (v) => n.update((x) => x.copyWith(minimapOnline: v))),
            SwitchListTile(title: Text(l.saveOriginal), subtitle: Text(l.saveOriginalHint), value: s.saveOriginal, onChanged: (v) => n.update((x) => x.copyWith(saveOriginal: v))),
            SwitchListTile(title: Text(l.ntpTitle), subtitle: Text(l.ntpHint), value: s.ntpEnabled, onChanged: (v) => n.update((x) => x.copyWith(ntpEnabled: v))),
          ]),
          section(Icons.palette_outlined, l.sectionApp, [
            label(l.language),
            segmented<String>([('system', l.systemDefault), ('vi', 'Tiếng Việt'), ('en', 'English')], s.languageCode, (v) => n.update((x) => x.copyWith(languageCode: v))),
            label(l.theme),
            segmented<String>([('system', l.systemDefault), ('light', l.themeLight), ('dark', l.themeDark)], s.themeMode, (v) => n.update((x) => x.copyWith(themeMode: v))),
            ListTile(leading: const Icon(Icons.shield_outlined), title: Text(l.about), trailing: const Icon(Icons.chevron_right), onTap: () => context.push(AppRoutes.about)),
          ]),
        ],
      ),
    );
  }
}
