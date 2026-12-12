import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:timestamp_camera/core/update/update_checker.dart';

void main() {
  test('version comparison handles v prefix, build suffix and 2-digit parts', () {
    expect(UpdateChecker.isNewer('v1.10.0', '1.9.3'), isTrue);
    expect(UpdateChecker.isNewer('v1.4.0', '1.4.0+5'), isFalse);
    expect(UpdateChecker.isNewer('1.3.9', '1.4.0'), isFalse);
    expect(UpdateChecker.isNewer('2.0', '1.9.9'), isTrue);
  });

  test('parses release JSON and finds the APK asset', () async {
    final checker = UpdateChecker(
      fetch: (_) async => jsonEncode({
        'tag_name': 'v1.5.0',
        'html_url': 'https://example.test/r',
        'assets': [
          {'name': 'notes.txt', 'browser_download_url': 'https://example.test/n'},
          {'name': 'App.apk', 'browser_download_url': 'https://example.test/a.apk'},
        ],
      }),
    );
    final info = (await checker.check('1.4.0'))!;
    expect(info.isNewer, isTrue);
    expect(info.latestVersion, '1.5.0');
    expect(info.apkUrl, 'https://example.test/a.apk');
    expect((await checker.check('1.5.0'))!.isNewer, isFalse);
  });

  test('returns null when offline or malformed', () async {
    expect(await UpdateChecker(fetch: (_) async => throw Exception('offline')).check('1.0.0'), isNull);
    expect(await UpdateChecker(fetch: (_) async => '{}').check('1.0.0'), isNull);
  });

  group('pickApk', () {
    Map a(String n) => {'name': n, 'browser_download_url': 'https://x/$n'};

    test('prefers the file for this ABI', () {
      final assets = [a('app-armeabi-v7a.apk'), a('app-arm64-v8a.apk'), a('app-x86_64.apk')];
      expect(UpdateChecker.pickApk(assets, 'arm64-v8a'), 'https://x/app-arm64-v8a.apk');
      expect(UpdateChecker.pickApk(assets, 'armeabi-v7a'), 'https://x/app-armeabi-v7a.apk');
    });

    test('falls back to the universal APK, then to any APK', () {
      expect(UpdateChecker.pickApk([a('TimestampCamera-v1.5.0.apk')], 'arm64-v8a'), 'https://x/TimestampCamera-v1.5.0.apk');
      expect(UpdateChecker.pickApk([a('app-x86_64.apk'), a('notes.txt')], 'arm64-v8a'), 'https://x/app-x86_64.apk');
      expect(UpdateChecker.pickApk([a('notes.txt')], 'arm64-v8a'), isNull);
      expect(UpdateChecker.pickApk([a('app-arm64-v8a.apk')], null), 'https://x/app-arm64-v8a.apk');
    });
  });
}
