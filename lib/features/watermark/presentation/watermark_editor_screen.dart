import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../app/providers.dart';
import '../../../core/utils/date_formats.dart';
import '../../../l10n/app_localizations.dart';
import '../../location/domain/entities/location_info.dart';
import '../domain/entities/watermark_config.dart';
import '../domain/entities/watermark_templates.dart';
import '../domain/usecases/build_watermark_lines.dart';
import 'profile_bar.dart';
import 'watermark_overlay.dart';

class WatermarkEditorScreen extends ConsumerStatefulWidget {
  const WatermarkEditorScreen({super.key});

  @override
  ConsumerState<WatermarkEditorScreen> createState() => _WatermarkEditorScreenState();
}

class _WatermarkEditorScreenState extends ConsumerState<WatermarkEditorScreen> {
  late WatermarkConfig _c = ref.read(watermarkProvider);
  late final _note = TextEditingController(text: _c.note);
  late final _project = TextEditingController(text: _c.projectName);
  late final _author = TextEditingController(text: _c.authorName);

  static const _textColors = [0xFFFFFFFF, 0xFFFFEB3B, 0xFF000000, 0xFF80D8FF];
  static const _offsets = <int?>[null, -480, -300, 0, 60, 420, 480, 540];

  void _set(WatermarkConfig next) {
    setState(() => _c = next);
    ref.read(watermarkProvider.notifier).set(next);
  }

  @override
  void dispose() {
    _note.dispose();
    _project.dispose();
    _author.dispose();
    super.dispose();
  }

  Future<void> _pickLogo() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1024, maxHeight: 1024);
    if (picked == null) return;
    final dir = await getApplicationDocumentsDirectory();
    final dest = p.join(dir.path, 'logo_${DateTime.now().millisecondsSinceEpoch}${p.extension(picked.path)}');
    await File(picked.path).copy(dest);
    if (!mounted) return;
    _set(_c.copyWith(logoPath: dest));
  }

  String _logoPlacementName(AppLocalizations l, LogoPlacement p) => switch (p) {
        LogoPlacement.withText => l.logoWithText,
        LogoPlacement.topLeft => l.logoTopLeft,
        LogoPlacement.topRight => l.logoTopRight,
        LogoPlacement.bottomLeft => l.logoBottomLeft,
        LogoPlacement.bottomRight => l.logoBottomRight,
        LogoPlacement.center => l.logoCenter,
        LogoPlacement.tiled => l.logoTiled,
      };

  String _fieldName(AppLocalizations l, WatermarkField f) => switch (f) {
        WatermarkField.dateTime => l.fieldDateTime,
        WatermarkField.timezone => l.fieldTimezone,
        WatermarkField.coordinates => l.fieldCoordinates,
        WatermarkField.address => l.fieldAddress,
        WatermarkField.altitude => l.fieldAltitude,
        WatermarkField.compass => l.fieldCompass,
        WatermarkField.speed => l.fieldSpeed,
        WatermarkField.photoIndex => l.fieldIndex,
        WatermarkField.note => l.fieldNote,
        WatermarkField.project => l.fieldProject,
        WatermarkField.author => l.fieldAuthor,
      };

  String _templateName(AppLocalizations l, String id) => switch (id) {
        'minimal' => l.tplMinimal,
        'full' => l.tplFull,
        'delivery' => l.tplDelivery,
        'construction' => l.tplConstruction,
        'inspection' => l.tplInspection,
        'realestate' => l.tplRealEstate,
        'security' => l.tplSecurity,
        _ => l.tplAttendance,
      };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final lines = BuildWatermarkLines.build(
      _c,
      WatermarkData(
        time: DateTime.now(),
        location: const LocationInfo(latitude: 10.776900, longitude: 106.700900, accuracyMeters: 8, altitude: 12),
        address: '1 Nguyễn Huệ, Quận 1, TP. Hồ Chí Minh',
        headingDegrees: 45,
        noLocationText: l.noLocation,
        locale: locale,
      ),
    );
    final enabled = _c.fields;
    final disabled = WatermarkField.values.where((f) => !enabled.contains(f)).toList();

    return Scaffold(
      appBar: AppBar(title: Text(l.editWatermark)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: AspectRatio(
              aspectRatio: 3 / 4,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Stack(fit: StackFit.expand, children: [
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF87CEEB), Color(0xFF3E7C4A), Color(0xFF5A4630)]),
                    ),
                  ),
                  WatermarkOverlay(config: _c, lines: lines),
                ]),
              ),
            ),
          ),
          _title(l.profiles),
          ProfileBar(onApplied: _reload),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Text(l.profileHint, style: Theme.of(context).textTheme.bodySmall),
          ),
          _title(l.templates),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final id in WatermarkTemplates.ids)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(_templateName(l, id)),
                      selected: _c.templateId == id,
                      onSelected: (_) {
                        final next = WatermarkTemplates.apply(id, _c);
                        _set(next);
                      },
                    ),
                  ),
              ],
            ),
          ),
          _title(l.fieldsOrder),
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            onReorderItem: (a, b) {
              final list = [...enabled];
              list.insert(b, list.removeAt(a));
              _set(_c.copyWith(fields: list));
            },
            children: [
              for (final f in enabled)
                ListTile(
                  key: ValueKey('on_${f.name}'),
                  leading: const Icon(Icons.drag_handle),
                  title: Text(_fieldName(l, f)),
                  trailing: Switch(value: true, onChanged: (_) => _set(_c.copyWith(fields: enabled.where((e) => e != f).toList()))),
                ),
            ],
          ),
          for (final f in disabled)
            ListTile(
              title: Text(_fieldName(l, f)),
              trailing: Switch(value: false, onChanged: (_) => _set(_c.copyWith(fields: [...enabled, f]))),
            ),
          _title(l.texts),
          _field(_note, l.fieldNote, (v) => _set(_c.copyWith(note: v))),
          _quickNotes(l),
          _field(_project, l.fieldProject, (v) => _set(_c.copyWith(projectName: v))),
          _field(_author, l.fieldAuthor, (v) => _set(_c.copyWith(authorName: v))),
          _title(l.logo),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              OutlinedButton.icon(onPressed: _pickLogo, icon: const Icon(Icons.image_outlined), label: Text(l.chooseLogo)),
              const SizedBox(width: 12),
              if (_c.logoPath.isNotEmpty) TextButton(onPressed: () => _set(_c.copyWith(logoPath: '')), child: Text(l.removeLogo)),
            ]),
          ),
          if (_c.logoPath.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(spacing: 8, children: [
                for (final lp in LogoPlacement.values)
                  ChoiceChip(
                    label: Text(_logoPlacementName(l, lp)),
                    selected: _c.logoPlacement == lp,
                    onSelected: (_) => _set(switch (lp) {
                      // "Faint" modes start semi-transparent so they do not hide the photo.
                      LogoPlacement.center || LogoPlacement.tiled => _c.copyWith(
                          logoPlacement: lp,
                          logoOpacity: _c.logoOpacity > 0.5 ? 0.25 : _c.logoOpacity,
                          logoSize: lp == LogoPlacement.center ? 0.4 : 0.15),
                      _ => _c.copyWith(logoPlacement: lp, logoOpacity: 1.0, logoSize: 0.12),
                    }),
                  ),
              ]),
            ),
            if (_c.logoPlacement != LogoPlacement.withText) ...[
              _title(l.logoSize),
              Slider(min: 0.05, max: 0.8, value: _c.logoSize.clamp(0.05, 0.8), onChanged: (v) => _set(_c.copyWith(logoSize: v))),
            ],
            _title(l.logoOpacity),
            Slider(min: 0.05, max: 1, value: _c.logoOpacity.clamp(0.05, 1.0), onChanged: (v) => _set(_c.copyWith(logoOpacity: v))),
          ],
          _title(l.minimap),
          SwitchListTile(title: Text(l.minimapShow), value: _c.minimap, onChanged: (v) => _set(_c.copyWith(minimap: v))),
          if (_c.minimap) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(spacing: 8, children: [
                for (final mp in MinimapPlacement.values)
                  ChoiceChip(
                    label: Text(switch (mp) {
                      MinimapPlacement.topLeft => l.logoTopLeft,
                      MinimapPlacement.topRight => l.logoTopRight,
                      MinimapPlacement.bottomLeft => l.logoBottomLeft,
                      MinimapPlacement.bottomRight => l.logoBottomRight,
                    }),
                    selected: _c.minimapPlacement == mp,
                    onSelected: (_) => _set(_c.copyWith(minimapPlacement: mp)),
                  ),
              ]),
            ),
            Slider(min: 0.12, max: 0.4, value: _c.minimapSize.clamp(0.12, 0.4), onChanged: (v) => _set(_c.copyWith(minimapSize: v))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(l.minimapHint, style: Theme.of(context).textTheme.bodySmall),
            ),
          ],
          _title(l.dateFormat),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: DropdownButton<String>(
              isExpanded: true,
              value: _c.dateFormatId,
              onChanged: (v) => _set(_c.copyWith(dateFormatId: v)),
              items: [
                for (final o in WatermarkDateFormats.options)
                  DropdownMenuItem(value: o.id, child: Text(WatermarkDateFormats.format(DateTime.now(), o.id, locale: locale))),
              ],
            ),
          ),
          _title(l.timezone),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: DropdownButton<int?>(
              isExpanded: true,
              value: _offsets.contains(_c.utcOffsetMinutes) ? _c.utcOffsetMinutes : null,
              onChanged: (v) => _set(v == null ? _c.copyWith(clearUtcOffset: true) : _c.copyWith(utcOffsetMinutes: v)),
              items: [
                for (final o in _offsets)
                  DropdownMenuItem(
                    value: o,
                    child: Text(o == null ? l.systemDefault : BuildWatermarkLines.timezoneLabel(DateTime.now(), _c.copyWith(utcOffsetMinutes: o))),
                  ),
              ],
            ),
          ),
          _title(l.font),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(spacing: 8, runSpacing: 4, children: [
              for (final f in WatermarkFont.values)
                ChoiceChip(
                  label: Text(_fontName(l, f), style: TextStyle(fontFamily: _fontFamily(f))),
                  selected: _c.font == f,
                  onSelected: (_) => _set(_c.copyWith(font: f)),
                ),
            ]),
          ),
          _title(l.size),
          Slider(min: 0.015, max: 0.05, value: _c.fontScale.clamp(0.015, 0.05), onChanged: (v) => _set(_c.copyWith(fontScale: v))),
          _title(l.margin),
          Slider(min: 0, max: 3, value: _c.marginScale.clamp(0.0, 3.0), onChanged: (v) => _set(_c.copyWith(marginScale: v))),
          _title(l.opacity),
          Slider(min: 0.2, max: 1, value: _c.opacity.clamp(0.2, 1.0), onChanged: (v) => _set(_c.copyWith(opacity: v))),
          SwitchListTile(title: Text(l.bold), value: _c.bold, onChanged: (v) => _set(_c.copyWith(bold: v))),
          _title(l.position),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(spacing: 8, children: [
              for (final p in WatermarkPosition.values)
                ChoiceChip(label: Text(_positionName(l, p)), selected: _c.position == p, onSelected: (_) => _set(_c.copyWith(position: p))),
            ]),
          ),
          _title(l.alignment),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SegmentedButton<WatermarkAlign>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: WatermarkAlign.left, icon: Icon(Icons.format_align_left)),
                ButtonSegment(value: WatermarkAlign.center, icon: Icon(Icons.format_align_center)),
                ButtonSegment(value: WatermarkAlign.right, icon: Icon(Icons.format_align_right)),
              ],
              selected: {_c.align},
              onSelectionChanged: (v) => _set(_c.copyWith(align: v.first)),
            ),
          ),
          _title(l.textColor),
          _swatches(_textColors, _c.textColor, (v) => _set(_c.copyWith(textColor: v))),
        ],
      ),
    );
  }

  String _fontName(AppLocalizations l, WatermarkFont f) => switch (f) {
        WatermarkFont.sans => l.fontSans,
        WatermarkFont.serif => l.fontSerif,
        WatermarkFont.mono => l.fontMono,
        WatermarkFont.condensed => l.fontCondensed,
        WatermarkFont.rounded => l.fontRounded,
        WatermarkFont.handwriting => l.fontHandwriting,
      };

  String? _fontFamily(WatermarkFont f) => switch (f) {
        WatermarkFont.sans => null,
        WatermarkFont.serif => 'serif',
        WatermarkFont.mono => 'monospace',
        WatermarkFont.condensed => 'sans-serif-condensed',
        WatermarkFont.rounded => 'sans-serif-medium',
        WatermarkFont.handwriting => 'cursive',
      };

  String _positionName(AppLocalizations l, WatermarkPosition p) => switch (p) {
        WatermarkPosition.topLeft => l.posTopLeft,
        WatermarkPosition.topRight => l.posTopRight,
        WatermarkPosition.bottomLeft => l.posBottomLeft,
        WatermarkPosition.bottomRight => l.posBottomRight,
        WatermarkPosition.bottomCenter => l.posBottomCenter,
      };

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(t, style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary)),
      );

  /// A profile was applied elsewhere: refresh local state and the text fields.
  void _reload(WatermarkConfig cfg) {
    setState(() => _c = cfg);
    _note.text = cfg.note;
    _project.text = cfg.projectName;
    _author.text = cfg.authorName;
  }

  Widget _quickNotes(AppLocalizations l) {
    final notes = ref.watch(quickNotesProvider);
    final current = _note.text.trim();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, children: [
          for (final n in notes)
            GestureDetector(
              onLongPress: () => ref.read(quickNotesProvider.notifier).remove(n),
              child: ActionChip(
                label: Text(n),
                onPressed: () {
                  _note.text = n;
                  _set(_c.copyWith(note: n));
                },
              ),
            ),
          if (current.isNotEmpty && !notes.contains(current))
            ActionChip(
              avatar: const Icon(Icons.add, size: 18),
              label: Text(l.addQuickNote),
              onPressed: () => ref.read(quickNotesProvider.notifier).add(current),
            ),
        ]),
        Text(l.quickNotesHint, style: Theme.of(context).textTheme.bodySmall),
      ]),
    );
  }

  Widget _field(TextEditingController c, String label, ValueChanged<String> onChanged) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: TextField(controller: c, decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()), onChanged: onChanged),
      );

  Widget _swatches(List<int> colors, int current, ValueChanged<int> onPick) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Wrap(spacing: 12, children: [
          for (final c in colors)
            GestureDetector(
              onTap: () => onPick(c),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Color(c),
                  shape: BoxShape.circle,
                  border: Border.all(color: c == current ? Theme.of(context).colorScheme.primary : Colors.grey, width: c == current ? 3 : 1),
                ),
              ),
            ),
        ]),
      );
}
