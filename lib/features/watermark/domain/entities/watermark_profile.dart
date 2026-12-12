import 'watermark_config.dart';

/// A named watermark setup, e.g. "Site A" or "Deliveries": template, project
/// name, note, logo and every other [WatermarkConfig] field.
class WatermarkProfile {
  const WatermarkProfile({required this.id, required this.name, required this.config});

  factory WatermarkProfile.fromJson(Map<String, dynamic> json) => WatermarkProfile(
        id: (json['id'] as String?) ?? DateTime.now().microsecondsSinceEpoch.toString(),
        name: (json['name'] as String?) ?? '',
        config: WatermarkConfig.fromJson((json['config'] as Map?)?.cast<String, dynamic>() ?? const {}),
      );

  final String id;
  final String name;
  final WatermarkConfig config;

  WatermarkProfile copyWith({String? name, WatermarkConfig? config}) =>
      WatermarkProfile(id: id, name: name ?? this.name, config: config ?? this.config);

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'config': config.toJson()};
}

/// All profiles plus which one is active (null = unsaved ad-hoc settings).
class WatermarkProfiles {
  const WatermarkProfiles({this.profiles = const [], this.activeId});

  final List<WatermarkProfile> profiles;
  final String? activeId;

  WatermarkProfile? get active {
    for (final p in profiles) {
      if (p.id == activeId) return p;
    }
    return null;
  }
}
