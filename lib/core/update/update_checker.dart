import 'dart:convert';
import 'dart:ffi' show Abi;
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
  UpdateChecker({this.repo = 'bantrecode/TimestampCamera', Future<String> Function(Uri)? fetch, String? abi})
      : _fetch = fetch ?? _httpGet,
        _abi = abi ?? currentAbiName();

  final String repo;
  final Future<String> Function(Uri) _fetch;
  final String? _abi;

  static const _abiNames = ['arm64-v8a', 'armeabi-v7a', 'x86_64', 'x86'];

  /// Android ABI folder name of the running app ("arm64-v8a"...), null elsewhere.
  static String? currentAbiName() {
    final abi = Abi.current();
    if (abi == Abi.androidArm64) return 'arm64-v8a';
    if (abi == Abi.androidArm) return 'armeabi-v7a';
    if (abi == Abi.androidX64) return 'x86_64';
    return null;
  }

  /// Picks the APK for [abi]: a per-ABI file if present, else a universal one
  /// (no ABI in its name), else any APK.
  static String? pickApk(List<Map> assets, String? abi) {
    final apks = [
      for (final a in assets)
        if (((a['name'] as String?) ?? '').toLowerCase().endsWith('.apk')) a,
    ];
    String? url(Map a) => a['browser_download_url'] as String?;
    bool has(Map a, String s) => ((a['name'] as String?) ?? '').toLowerCase().contains(s);
    if (abi != null) {
      for (final a in apks) {
        if (has(a, abi)) return url(a);
      }
    }
    for (final a in apks) {
      if (!_abiNames.any((n) => has(a, n))) return url(a);
    }
    return apks.isEmpty ? null : url(apks.last);
  }

  /// Returns null when offline or the response is unusable.
  Future<UpdateInfo?> check(String currentVersion) async {
    try {
      final body = await _fetch(Uri.https('api.github.com', '/repos/$repo/releases/latest'));
      final json = jsonDecode(body) as Map<String, dynamic>;
      final tag = json['tag_name'] as String?;
      if (tag == null) return null;
      final apk = pickApk([for (final a in (json['assets'] as List? ?? const [])) if (a is Map) a], _abi);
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
