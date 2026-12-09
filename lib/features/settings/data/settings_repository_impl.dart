import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../watermark/domain/entities/watermark_config.dart';
import '../domain/entities/app_settings.dart';
import '../domain/repositories/settings_repository.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  SettingsRepositoryImpl(this._prefs);
  final SharedPreferences _prefs;

  static const _settingsKey = 'app_settings_v1';
  static const _watermarkKey = 'watermark_config_v1';

  Map<String, dynamic>? _read(String key) {
    final raw = _prefs.getString(key);
    if (raw == null) return null;
    try {
      final v = jsonDecode(raw);
      return v is Map<String, dynamic> ? v : null;
    } catch (_) {
      return null; // corrupt data: fall back to defaults
    }
  }

  @override
  AppSettings loadSettings() {
    final j = _read(_settingsKey);
    return j == null ? const AppSettings() : AppSettings.fromJson(j);
  }

  @override
  Future<void> saveSettings(AppSettings s) => _prefs.setString(_settingsKey, jsonEncode(s.toJson()));

  @override
  WatermarkConfig loadWatermark() {
    final j = _read(_watermarkKey);
    return j == null ? const WatermarkConfig() : WatermarkConfig.fromJson(j);
  }

  @override
  Future<void> saveWatermark(WatermarkConfig c) => _prefs.setString(_watermarkKey, jsonEncode(c.toJson()));
}
