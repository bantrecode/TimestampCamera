import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/entities/app_settings.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context)!;
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);

    Widget section(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
          child: Text(t, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold)),
        );

    return Scaffold(
      appBar: AppBar(title: Text(l.settings)),
      body: ListView(
        children: [
          section(l.sectionPhoto),
          ListTile(
            title: Text(l.photoQuality),
            trailing: SegmentedButton<PhotoQuality>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: PhotoQuality.max, label: Text(l.qualityMax)),
                ButtonSegment(value: PhotoQuality.balanced, label: Text(l.qualityBalanced)),
              ],
              selected: {s.quality},
              onSelectionChanged: (v) => n.update((x) => x.copyWith(quality: v.first)),
            ),
          ),
          ListTile(
            title: Text(l.photoFormat),
            subtitle: Text(l.formatHint),
            trailing: SegmentedButton<PhotoFormat>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: PhotoFormat.jpeg, label: Text('JPEG')),
                ButtonSegment(value: PhotoFormat.heic, label: Text('HEIC')),
              ],
              selected: {s.format},
              onSelectionChanged: (v) => n.update((x) => x.copyWith(format: v.first)),
            ),
          ),
          SwitchListTile(title: Text(l.extensions), subtitle: Text(l.extensionsHint), value: s.extensions, onChanged: (v) => n.update((x) => x.copyWith(extensions: v))),
          section(l.sectionAntiBlur),
          ListTile(
            title: Text(l.burst),
            subtitle: Text(l.burstHint),
            trailing: DropdownButton<BurstMode>(
              value: s.burst,
              onChanged: (v) => n.update((x) => x.copyWith(burst: v)),
              items: [
                DropdownMenuItem(value: BurstMode.off, child: Text(l.burstOff)),
                DropdownMenuItem(value: BurstMode.auto, child: Text(l.burstAuto)),
                DropdownMenuItem(value: BurstMode.on, child: Text(l.burstOn)),
              ],
            ),
          ),
          SwitchListTile(title: Text(l.captureWhenSteady), subtitle: Text(l.captureWhenSteadyHint), value: s.captureWhenSteady, onChanged: (v) => n.update((x) => x.copyWith(captureWhenSteady: v))),
          section(l.sectionWatermark),
          SwitchListTile(title: Text(l.watermarkEnabled), value: s.watermarkEnabled, onChanged: (v) => n.update((x) => x.copyWith(watermarkEnabled: v))),
          ListTile(title: Text(l.editWatermark), trailing: const Icon(Icons.chevron_right), onTap: () => context.push(AppRoutes.watermark)),
          SwitchListTile(title: Text(l.saveOriginal), subtitle: Text(l.saveOriginalHint), value: s.saveOriginal, onChanged: (v) => n.update((x) => x.copyWith(saveOriginal: v))),
          section(l.sectionApp),
          ListTile(
            title: Text(l.language),
            trailing: DropdownButton<String>(
              value: s.languageCode,
              onChanged: (v) => n.update((x) => x.copyWith(languageCode: v)),
              items: [
                DropdownMenuItem(value: 'system', child: Text(l.systemDefault)),
                const DropdownMenuItem(value: 'vi', child: Text('Tiếng Việt')),
                const DropdownMenuItem(value: 'en', child: Text('English')),
              ],
            ),
          ),
          ListTile(
            title: Text(l.theme),
            trailing: DropdownButton<String>(
              value: s.themeMode,
              onChanged: (v) => n.update((x) => x.copyWith(themeMode: v)),
              items: [
                DropdownMenuItem(value: 'system', child: Text(l.systemDefault)),
                DropdownMenuItem(value: 'light', child: Text(l.themeLight)),
                DropdownMenuItem(value: 'dark', child: Text(l.themeDark)),
              ],
            ),
          ),
          ListTile(title: Text(l.about), trailing: const Icon(Icons.chevron_right), onTap: () => context.push(AppRoutes.about)),
        ],
      ),
    );
  }
}
