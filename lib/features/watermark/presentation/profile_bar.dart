import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/entities/watermark_config.dart';

/// Chips to switch between saved watermark profiles. Tap = apply,
/// long-press = rename / delete, "+" = save the current settings as a profile.
class ProfileBar extends ConsumerWidget {
  const ProfileBar({super.key, this.onApplied});

  /// Called after a profile is applied (the editor uses it to refresh its fields).
  final void Function(WatermarkConfig config)? onApplied;

  Future<String?> _askName(BuildContext context, String title, {String initial = ''}) {
    final l = AppLocalizations.of(context)!;
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, autofocus: true, decoration: InputDecoration(labelText: l.profileName)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: Text(l.save)),
        ],
      ),
    );
  }

  Future<void> _menu(BuildContext context, WidgetRef ref, String id, String name) async {
    final l = AppLocalizations.of(context)!;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.edit_outlined), title: Text(l.rename), onTap: () => Navigator.pop(ctx, 'rename')),
          ListTile(leading: const Icon(Icons.delete_outline), title: Text(l.delete), onTap: () => Navigator.pop(ctx, 'delete')),
        ]),
      ),
    );
    if (!context.mounted) return;
    if (action == 'delete') {
      await ref.read(profilesProvider.notifier).delete(id);
    } else if (action == 'rename') {
      final n = await _askName(context, l.rename, initial: name);
      if (n != null && n.isNotEmpty) await ref.read(profilesProvider.notifier).rename(id, n);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context)!;
    final state = ref.watch(profilesProvider);
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          for (final p in state.profiles)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onLongPress: () => _menu(context, ref, p.id, p.name),
                child: ChoiceChip(
                  label: Text(p.name),
                  selected: p.id == state.activeId,
                  onSelected: (_) async {
                    final cfg = await ref.read(profilesProvider.notifier).select(p.id);
                    if (cfg != null) onApplied?.call(cfg);
                  },
                ),
              ),
            ),
          ActionChip(
            avatar: const Icon(Icons.add, size: 18),
            label: Text(l.newProfile),
            onPressed: () async {
              final n = await _askName(context, l.newProfile);
              if (n != null && n.isNotEmpty) await ref.read(profilesProvider.notifier).create(n);
            },
          ),
        ],
      ),
    );
  }
}
