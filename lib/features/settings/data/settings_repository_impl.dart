import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../watermark/domain/entities/watermark_config.dart';
import '../../watermark/domain/entities/watermark_profile.dart';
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

  static const _profilesKey = 'watermark_profiles_v1';
  static const _activeProfileKey = 'watermark_active_profile_v1';
  static const _quickNotesKey = 'quick_notes_v1';

  @override
  WatermarkProfiles loadProfiles() {
    final raw = _prefs.getString(_profilesKey);
    var list = <WatermarkProfile>[];
    if (raw != null) {
      try {
        final v = jsonDecode(raw);
        if (v is List) {
          list = [for (final e in v) if (e is Map) WatermarkProfile.fromJson(e.cast<String, dynamic>())];
        }
      } catch (_) {
        // corrupt data: start with no profiles
      }
    }
    final id = _prefs.getString(_activeProfileKey);
    return WatermarkProfiles(profiles: list, activeId: list.any((p) => p.id == id) ? id : null);
  }

  @override
  Future<void> saveProfiles(WatermarkProfiles p) async {
    await _prefs.setString(_profilesKey, jsonEncode([for (final e in p.profiles) e.toJson()]));
    final id = p.activeId;
    if (id == null) {
      await _prefs.remove(_activeProfileKey);
    } else {
      await _prefs.setString(_activeProfileKey, id);
    }
  }

  @override
  List<String> loadQuickNotes() => _prefs.getStringList(_quickNotesKey) ?? const [];

  @override
  Future<void> saveQuickNotes(List<String> notes) => _prefs.setStringList(_quickNotesKey, notes);
}
