import 'package:intl/intl.dart';

import '../../features/settings/domain/entities/app_settings.dart';

/// Builds file names (without extension) for saved photos.
abstract final class FileNames {
  static String build({
    required String prefix,
    required FileNameMode mode,
    required DateTime time,
    required int index,
    String suffix = '',
  }) {
    final safe = AppSettings.sanitizePrefix(prefix);
    final i = index.toString().padLeft(mode == FileNameMode.counter ? 4 : 3, '0');
    final base = switch (mode) {
      FileNameMode.dateTime => '${safe}_${DateFormat('yyyyMMdd_HHmmss').format(time)}_$i',
      FileNameMode.counter => '${safe}_$i',
    };
    return '$base$suffix';
  }

  /// Validates a user-typed name: no separators/control chars, not empty.
  static String? sanitizeUserName(String raw) {
    final trimmed = raw.trim().replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '_');
    final noDots = trimmed.replaceAll(RegExp(r'^\.+|\.+$'), '');
    if (noDots.isEmpty) return null;
    return noDots.length > 80 ? noDots.substring(0, 80) : noDots;
  }
}
