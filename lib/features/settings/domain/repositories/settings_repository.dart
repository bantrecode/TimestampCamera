import '../../../watermark/domain/entities/watermark_config.dart';
import '../entities/app_settings.dart';

abstract class SettingsRepository {
  AppSettings loadSettings();
  Future<void> saveSettings(AppSettings settings);
  WatermarkConfig loadWatermark();
  Future<void> saveWatermark(WatermarkConfig config);
}
