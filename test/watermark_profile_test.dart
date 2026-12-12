import 'package:flutter_test/flutter_test.dart';
import 'package:timestamp_camera/features/watermark/domain/entities/watermark_config.dart';
import 'package:timestamp_camera/features/watermark/domain/entities/watermark_profile.dart';

void main() {
  minimapTests();
  test('profile JSON round trip keeps name and config', () {
    const p = WatermarkProfile(
      id: '1',
      name: 'Site A',
      config: WatermarkConfig(projectName: 'Site A', note: 'Inspection', logoPlacement: LogoPlacement.center),
    );
    final r = WatermarkProfile.fromJson(p.toJson());
    expect((r.id, r.name, r.config.projectName, r.config.note, r.config.logoPlacement),
        ('1', 'Site A', 'Site A', 'Inspection', LogoPlacement.center));
  });

  test('active resolves only an existing id', () {
    const p = WatermarkProfile(id: 'a', name: 'A', config: WatermarkConfig());
    expect(const WatermarkProfiles(profiles: [p], activeId: 'a').active, p);
    expect(const WatermarkProfiles(profiles: [p], activeId: 'x').active, isNull);
  });
}

void minimapTests() {
  test('minimap fields survive JSON and are clamped', () {
    final c = WatermarkConfig.fromJson(const WatermarkConfig(minimap: true, minimapPlacement: MinimapPlacement.bottomLeft, minimapSize: 0.3).toJson());
    expect((c.minimap, c.minimapPlacement, c.minimapSize), (true, MinimapPlacement.bottomLeft, 0.3));
    expect(WatermarkConfig.fromJson({'minimapSize': 5}).minimapSize, 0.5);
    expect(WatermarkConfig.fromJson({}).minimap, false);
  });
}
