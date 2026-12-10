import 'dart:convert';
import 'dart:io';

/// Result of asking GitHub whether a newer release exists.
class UpdateInfo {
  const UpdateInfo({required this.latestVersion, required this.isNewer, required this.pageUrl, this.apkUrl});
  final String latestVersion;
  final bool isNewer;

  /// Release page (always set).
  final String pageUrl;

  /// Direct APK download when the release has one.
  final String? apkUrl;
}

/// User-initiated update check against GitHub Releases. Never runs on its own.
class UpdateChecker {
  UpdateChecker({this.repo = 'bantrecode/TimestampCamera', Future<String> Function(Uri)? fetch})
      : _fetch = fetch ?? _httpGet;

  final String repo;
  final Future<String> Function(Uri) _fetch;

  /// Returns null when offline or the response is unusable.
  Future<UpdateInfo?> check(String currentVersion) async {
    try {
      final body = await _fetch(Uri.https('api.github.com', '/repos/$repo/releases/latest'));
      final json = jsonDecode(body) as Map<String, dynamic>;
      final tag = json['tag_name'] as String?;
      if (tag == null) return null;
      String? apk;
      for (final a in (json['assets'] as List? ?? const [])) {
        final name = (a as Map)['name'] as String? ?? '';
        if (name.toLowerCase().endsWith('.apk')) apk = a['browser_download_url'] as String?;
      }
      return UpdateInfo(
        latestVersion: tag.replaceFirst(RegExp(r'^v'), ''),
        isNewer: isNewer(tag, currentVersion),
        pageUrl: (json['html_url'] as String?) ?? 'https://github.com/$repo/releases/latest',
        apkUrl: apk,
      );
    } catch (_) {
      return null;
    }
  }

  /// Compares dotted versions ("v1.10.0" > "1.9.3"); ignores any "+build" suffix.
  static bool isNewer(String candidate, String current) {
    List<int> parse(String v) => v
        .replaceFirst(RegExp(r'^v'), '')
        .split('+')
        .first
        .split('.')
        .map((p) => int.tryParse(p.replaceAll(RegExp(r'[^0-9].*'), '')) ?? 0)
        .toList();
    final a = parse(candidate);
    final b = parse(current);
    for (var i = 0; i < 3; i++) {
      final x = i < a.length ? a[i] : 0;
      final y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }

  static Future<String> _httpGet(Uri uri) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.getUrl(uri);
      req.headers.set('Accept', 'application/vnd.github+json');
      req.headers.set('User-Agent', 'TimestampCamera');
      final res = await req.close().timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
      return await res.transform(utf8.decoder).join();
    } finally {
      client.close(force: true);
    }
  }
}
