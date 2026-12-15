import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/device_info_parser.dart';

/// Outcome of asking Gemini to read a device label.
class AiReadResult {
  const AiReadResult({this.info, this.error, this.confident = false});
  final DeviceInfo? info;

  /// The model says every field it returned is clearly visible/readable.
  final bool confident;

  /// Short machine-readable reason: `no_key`, `bad_key`, `network`, `quota`, `parse`.
  final String? error;
}

/// Cloud check of a label (Google Gemini API). It runs only while a key is
/// saved, and the UI skips it when there is no connection. The API key is
/// typed by the user and kept in local preferences, not shipped in the app.
///
/// The model is chosen automatically: the account's model list is fetched
/// once a day and the best available Flash model is used, falling back to the
/// next one when a model is retired (404) or overloaded (5xx).
class AiLabelReader {
  AiLabelReader({Future<(int, String)> Function(String, Uri, Map<String, String>, String)? send})
      : _send = send ?? _http;

  final Future<(int, String)> Function(String method, Uri, Map<String, String>, String) _send;

  static const _keyPref = 'gemini_api_key';
  static const _modelsPref = 'gemini_models';
  static const _modelsAtPref = 'gemini_models_at';
  static const _okPref = 'gemini_model_ok';
  static const _host = 'generativelanguage.googleapis.com';

  /// Used when the model list cannot be fetched. Verified on real labels.
  static const fallbackModels = ['gemini-3.5-flash-lite', 'gemini-flash-latest'];

  static const _prompt =
      'You read product labels. From this device/box label (text and/or photo), extract: '
      'serial number (S/N, "Số thứ tự", "Serial"), ALL MAC addresses, and the product '
      'model name (e.g. "Model", "Mẫu sản phẩm"). Put the part/product code '
      '(P/N, "Mã sản phẩm") in partNumber, not in model. A label may list several MACs '
      '(e.g. MAC-E ethernet, MAC-W wifi, MAC-B bluetooth): return each one in macs '
      'with type LAN, Wi-Fi, BT or empty. Copy characters exactly; '
      'distinguish 0/O and 1/I carefully. Use an empty string for anything not '
      'visible. Do not guess. The serial must be printed next to a serial caption '
      '(S/N, Serial, Số thứ tự, Số seri); a number that only appears inside a barcode '
      'or QR code, or a part code, is NOT a serial: leave serial empty. Keep the full '
      'model exactly as printed, including any suffix after a slash (e.g. FW-55BZ40L/1AF1). '
      'Set confident=true only if serial and model are unambiguous.';

  static Future<String> loadKey() async =>
      (await SharedPreferences.getInstance()).getString(_keyPref) ?? '';

  static Future<void> saveKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    if (key.trim().isEmpty) {
      await prefs.remove(_keyPref);
    } else {
      await prefs.setString(_keyPref, key.trim());
    }
    // A different key may see different models.
    await prefs.remove(_modelsPref);
    await prefs.remove(_modelsAtPref);
  }

  /// Best-first list of usable Flash models from a `models.list` response.
  ///
  /// Only plain text Flash / Flash-Lite models that support `generateContent`
  /// qualify (no image, audio, live or embedding variants). Stable beats
  /// preview, Flash-Lite (fast, cheap, enough to read labels) beats Flash, newer
  /// beats older, and the
  /// `-latest` aliases come last.
  static List<String> pickModels(String listBody) {
    try {
      final root = jsonDecode(listBody) as Map<String, dynamic>;
      final re = RegExp(r'^gemini-(?:(\d+(?:\.\d+)?)-)?flash(-lite)?(?:-(latest)|(-(?:preview|exp)[\w.\-]*))?$');
      final found = <({String name, double version, bool preview, bool lite, bool alias})>[];
      for (final m in (root['models'] as List? ?? const [])) {
        if (m is! Map) continue;
        final methods = (m['supportedGenerationMethods'] as List? ?? const []).cast<Object?>();
        if (!methods.contains('generateContent')) continue;
        final name = '${m['name'] ?? ''}'.replaceFirst('models/', '');
        final g = re.firstMatch(name);
        if (g == null) continue;
        found.add((
          name: name,
          version: double.tryParse(g.group(1) ?? '') ?? -1,
          preview: g.group(4) != null,
          lite: g.group(2) != null,
          alias: g.group(3) != null,
        ));
      }
      found.sort((a, b) {
        if (a.alias != b.alias) return a.alias ? 1 : -1;
        if (a.preview != b.preview) return a.preview ? 1 : -1;
        if (a.lite != b.lite) return a.lite ? -1 : 1;
        if (a.version != b.version) return b.version.compareTo(a.version);
        return a.name.compareTo(b.name);
      });
      return [for (final f in found) f.name];
    } catch (_) {
      return const [];
    }
  }

  Future<List<String>> _candidates(String key, {bool refresh = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final at = prefs.getInt(_modelsAtPref) ?? 0;
    final cached = prefs.getStringList(_modelsPref) ?? const [];
    final fresh = DateTime.now().millisecondsSinceEpoch - at < const Duration(hours: 24).inMilliseconds;
    final ok = prefs.getString(_okPref);
    List<String> withOk(List<String> l) => ok != null && l.contains(ok) ? [ok, ...l.where((e) => e != ok)] : l;
    if (!refresh && cached.isNotEmpty && fresh) return withOk(cached);
    try {
      final (status, body) = await _send(
        'GET',
        Uri.https(_host, '/v1beta/models', {'pageSize': '200'}),
        {'x-goog-api-key': key},
        '',
      );
      if (status == 200) {
        final picked = pickModels(body);
        if (picked.isNotEmpty) {
          await prefs.setStringList(_modelsPref, picked);
          await prefs.setInt(_modelsAtPref, DateTime.now().millisecondsSinceEpoch);
          return withOk(picked);
        }
      }
    } catch (_) {
      // offline or blocked: use what we have
    }
    return withOk(cached.isNotEmpty ? cached : fallbackModels);
  }

  /// Sends [imageBytes] (a downscaled PNG/JPEG, optional) plus the on-device OCR text as a hint.
  Future<AiReadResult> read({
    List<int>? imageBytes,
    String mimeType = 'image/jpeg',
    String ocrHint = '',
  }) async {
    final key = await loadKey();
    if (key.isEmpty) return const AiReadResult(error: 'no_key');
    final body = jsonEncode({
      'contents': [
        {
          'parts': [
            {'text': ocrHint.isEmpty ? _prompt : '$_prompt\nOn-device OCR (may contain mistakes):\n$ocrHint'},
            if (imageBytes != null)
              {
                'inline_data': {'mime_type': mimeType, 'data': base64Encode(imageBytes)},
              },
          ],
        },
      ],
      'generationConfig': {
        'temperature': 0,
        'responseMimeType': 'application/json',
        'responseSchema': {
          'type': 'OBJECT',
          'properties': {
            'serial': {'type': 'STRING'},
            'macs': {
              'type': 'ARRAY',
              'items': {
                'type': 'OBJECT',
                'properties': {
                  'type': {'type': 'STRING'},
                  'address': {'type': 'STRING'},
                },
                'required': ['type', 'address'],
              },
            },
            'model': {'type': 'STRING'},
            'partNumber': {'type': 'STRING'},
            'confident': {'type': 'BOOLEAN'},
          },
          'required': ['serial', 'macs', 'model', 'partNumber', 'confident'],
        },
      },
    });

    var models = await _candidates(key);
    var refreshed = false;
    var status = 0;
    var text = '';
    var failedNetwork = false;
    for (var i = 0; i < models.length && i < 6; i++) {
      try {
        (status, text) = await _send(
          'POST',
          Uri.https(_host, '/v1beta/models/${models[i]}:generateContent'),
          {'x-goog-api-key': key},
          body,
        );
        failedNetwork = false;
      } catch (_) {
        failedNetwork = true; // timeout / no route: try the next model once
        continue;
      }
      if (status == 200) {
        (await SharedPreferences.getInstance()).setString(_okPref, models[i]);
        break;
      }
      // 404 = model retired, 429 on one model, 5xx = overloaded: move on.
      final retryable = status == 404 || status == 429 || status >= 500;
      if (!retryable) break;
      if (status == 404 && !refreshed) {
        // The cached list is stale: refetch it and restart with fresh names.
        refreshed = true;
        models = await _candidates(key, refresh: true);
        i = -1;
      }
    }
    if (failedNetwork) return const AiReadResult(error: 'network');
    if (status == 400 || status == 401 || status == 403) {
      return const AiReadResult(error: 'bad_key');
    }
    if (status == 429) return const AiReadResult(error: 'quota');
    if (status != 200) return const AiReadResult(error: 'network');
    final info = parseResponse(text);
    return info == null ? const AiReadResult(error: 'parse') : AiReadResult(info: info, confident: confident(text));
  }

  static bool confident(String responseBody) {
    try {
      final root = jsonDecode(responseBody) as Map<String, dynamic>;
      final parts = ((root['candidates'] as List).first as Map)['content']['parts'] as List;
      final data = jsonDecode((parts.first as Map)['text'] as String) as Map<String, dynamic>;
      return data['confident'] == true;
    } catch (_) {
      return false;
    }
  }

  /// Pulls the JSON the model produced out of a `generateContent` response.
  static DeviceInfo? parseResponse(String responseBody) {
    try {
      final root = jsonDecode(responseBody) as Map<String, dynamic>;
      final parts = ((root['candidates'] as List).first as Map)['content']['parts'] as List;
      final data = jsonDecode((parts.first as Map)['text'] as String) as Map<String, dynamic>;
      String s(String k) => ((data[k] as String?) ?? '').trim();
      final macList = <String>[];
      for (final e in (data['macs'] as List? ?? const [])) {
        if (e is! Map) continue;
        final addr = DeviceInfoParser.normalizeMac('${e['address'] ?? ''}');
        if (addr.isEmpty || macList.any((x) => x.endsWith(addr))) continue;
        final type = '${e['type'] ?? ''}'.trim();
        macList.add(type.isEmpty ? addr : '$type: $addr');
      }
      final mac = macList.length == 1 ? macList.first.split(' ').last : macList.join('\n');
      final model = s('model');
      return DeviceInfo(
        serial: s('serial'),
        mac: mac,
        model: model.isNotEmpty ? model : s('partNumber'),
      );
    } catch (_) {
      return null;
    }
  }

  static Future<(int, String)> _http(String method, Uri uri, Map<String, String> headers, String body) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.openUrl(method, uri);
      req.headers.contentType = ContentType.json;
      headers.forEach(req.headers.set);
      if (body.isNotEmpty) req.add(utf8.encode(body));
      final res = await req.close().timeout(const Duration(seconds: 45));
      return (res.statusCode, await res.transform(utf8.decoder).join());
    } finally {
      client.close(force: true);
    }
  }
}
