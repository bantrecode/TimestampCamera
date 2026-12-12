import '../../../watermark/domain/entities/watermark_config.dart';
import '../../../watermark/domain/entities/watermark_profile.dart';
import '../entities/app_settings.dart';

abstract class SettingsRepository {
  AppSettings loadSettings();
  Future<void> saveSettings(AppSettings settings);
  WatermarkConfig loadWatermark();
  Future<void> saveWatermark(WatermarkConfig config);
  WatermarkProfiles loadProfiles();
  Future<void> saveProfiles(WatermarkProfiles profiles);

  /// Reusable one-tap note phrases.
  List<String> loadQuickNotes();
  Future<void> saveQuickNotes(List<String> notes);
}
