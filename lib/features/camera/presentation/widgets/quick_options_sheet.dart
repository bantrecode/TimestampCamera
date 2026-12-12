import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../settings/domain/entities/app_settings.dart';
import '../../../watermark/presentation/profile_bar.dart';

Future<void> showQuickOptions(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _QuickOptions(),
    );

/// Fast access to the settings people change while shooting.
class _QuickOptions extends ConsumerWidget {
  const _QuickOptions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context)!;
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);

    Widget chips<T>(String title, List<(T, String)> items, T current, void Function(T) onPick) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            Wrap(spacing: 8, children: [
              for (final (value, label) in items) ChoiceChip(label: Text(label), selected: value == current, onSelected: (_) => onPick(value)),
            ]),
          ]),
        );

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 8, bottom: 4), child: Text(l.profiles, style: Theme.of(context).textTheme.titleSmall)),
          const Padding(padding: EdgeInsets.only(bottom: 8), child: SizedBox(height: 48, child: ProfileBar())),
          chips<FrameAspect>(l.aspectRatio, [for (final a in FrameAspect.values) (a, a.label)], s.aspect, (v) => n.update((x) => x.copyWith(aspect: v))),
          chips<int>(l.timer, [(0, l.off), (3, '3s'), (5, '5s'), (10, '10s')], s.timerSeconds, (v) => n.update((x) => x.copyWith(timerSeconds: v, intervalSeconds: v > 0 ? 0 : x.intervalSeconds))),
          chips<int>(l.intervalShooting, [(0, l.off), (5, '5s'), (10, '10s'), (30, '30s'), (60, '60s')], s.intervalSeconds, (v) => n.update((x) => x.copyWith(intervalSeconds: v, timerSeconds: v > 0 ? 0 : x.timerSeconds))),
          chips<BurstMode>(l.burst, [(BurstMode.off, l.burstOff), (BurstMode.auto, l.burstAuto), (BurstMode.on, l.burstOn)], s.burst, (v) => n.update((x) => x.copyWith(burst: v))),
          chips<PhotoQuality>(l.photoQuality, [(PhotoQuality.max, l.qualityMax), (PhotoQuality.balanced, l.qualityBalanced)], s.quality, (v) => n.update((x) => x.copyWith(quality: v))),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(l.watermarkEnabled), value: s.watermarkEnabled, onChanged: (v) => n.update((x) => x.copyWith(watermarkEnabled: v))),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(l.touchToShoot), value: s.touchToShoot, onChanged: (v) => n.update((x) => x.copyWith(touchToShoot: v))),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(l.shutterSound), value: s.shutterSound, onChanged: (v) => n.update((x) => x.copyWith(shutterSound: v))),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(l.captureWhenSteady), value: s.captureWhenSteady, onChanged: (v) => n.update((x) => x.copyWith(captureWhenSteady: v))),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(l.grid), value: s.grid, onChanged: (v) => n.update((x) => x.copyWith(grid: v))),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(l.scanAfterCapture), value: s.scanAfterCapture, onChanged: (v) => n.update((x) => x.copyWith(scanAfterCapture: v))),
        ]),
      ),
    );
  }
}
