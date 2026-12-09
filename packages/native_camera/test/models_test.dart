import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:native_camera/native_camera.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('CameraLens parses map', () {
    final lens = CameraLens.fromMap({
      'id': '0',
      'kind': 'main',
      'facing': 'back',
      'maxWidth': 8000,
      'maxHeight': 6000,
    });
    expect(lens.kind, LensKind.main);
    expect(lens.megapixels, 48);
    expect(lens.zoomRatio, 1.0);
  });

  test('CaptureOptions serialises', () {
    final map = const CaptureOptions(jpegQuality: 97).toMap();
    expect(map['jpegQuality'], 97);
    expect(map['format'], 'jpeg');
  });

  test('WatermarkRequest serialises font scale', () {
    final map = const WatermarkRequest(
      inputPath: 'a',
      outputPath: 'b',
      lines: ['x'],
    ).toMap();
    expect(map['fontScale'], 0.028);
  });

  test('method channel maps calls and errors', () async {
    const channel = MethodChannel('native_camera');
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'capture') {
        throw PlatformException(code: 'no_camera', message: 'busy');
      }
      if (call.method == 'createPreview') return 7;
      return null;
    });
    final cam = MethodChannelNativeCamera();
    expect(await cam.createPreview(const CameraConfig()), 7);
    await cam.setZoom(2);
    await expectLater(
      cam.capture(const CaptureOptions()),
      throwsA(isA<NativeCameraException>()
          .having((e) => e.code, 'code', 'no_camera')),
    );
    expect(calls, ['createPreview', 'setZoom', 'capture']);
  });
}
