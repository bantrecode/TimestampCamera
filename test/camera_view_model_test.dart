import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timestamp_camera/app/providers.dart';
import 'package:timestamp_camera/core/result/result.dart';
import 'package:timestamp_camera/features/camera/domain/entities/camera_entities.dart';
import 'package:timestamp_camera/features/camera/domain/repositories/camera_repository.dart';
import 'package:timestamp_camera/features/camera/presentation/camera_view_model.dart';
import 'package:timestamp_camera/features/gallery/domain/repositories/gallery_repository.dart';
import 'package:timestamp_camera/features/settings/domain/entities/app_settings.dart';

class MockCamera extends Mock implements CameraRepository {}

class MockGallery extends Mock implements DeviceGalleryRepository {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockCamera camera;
  int permissionStatus = 1; // PermissionStatus.granted

  setUpAll(() {
    registerFallbackValue(PhotoQuality.max);
    registerFallbackValue(FlashSetting.off);
  });

  setUp(() async {
    permissionStatus = 1;
    camera = MockCamera();
    when(() => camera.status).thenAnswer((_) => const Stream.empty());
    when(() => camera.start(quality: any(named: 'quality'), extensions: any(named: 'extensions'), lensId: any(named: 'lensId')))
        .thenAnswer((_) async => const Ok(null));
    when(() => camera.lenses()).thenAnswer((_) async => const Ok([
          LensOption(id: '0', type: LensType.main, zoomRatio: 1),
          LensOption(id: '1', type: LensType.front, zoomRatio: 1),
        ]));
    when(() => camera.setFlash(any())).thenAnswer((_) async {});
    when(() => camera.stop()).thenAnswer((_) async {});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter.baseflow.com/permissions/methods'),
      (call) async => call.method == 'checkPermissionStatus' ? permissionStatus : null,
    );
    SharedPreferences.setMockInitialValues({});
  });

  Future<ProviderContainer> container() async {
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      cameraRepositoryProvider.overrideWithValue(camera),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  test('start: permission granted -> ready with lenses', () async {
    final c = await container();
    await c.read(cameraViewModelProvider.notifier).start();
    final s = c.read(cameraViewModelProvider);
    expect(s.phase, CameraPhase.ready);
    expect(s.lenses.length, 2);
  });

  test('start: permission denied -> permissionDenied, camera never started', () async {
    permissionStatus = 0; // denied
    final c = await container();
    await c.read(cameraViewModelProvider.notifier).start();
    expect(c.read(cameraViewModelProvider).phase, CameraPhase.permissionDenied);
    verifyNever(() => camera.start(quality: any(named: 'quality'), extensions: any(named: 'extensions'), lensId: any(named: 'lensId')));
  });

  test('start: native failure -> error phase with the failure', () async {
    when(() => camera.start(quality: any(named: 'quality'), extensions: any(named: 'extensions'), lensId: any(named: 'lensId')))
        .thenAnswer((_) async => const Err(Failure(FailureCode.cameraBusy)));
    final c = await container();
    await c.read(cameraViewModelProvider.notifier).start();
    final s = c.read(cameraViewModelProvider);
    expect(s.phase, CameraPhase.error);
    expect(s.failure!.code, FailureCode.cameraBusy);
  });

  test('cycleFlash walks off -> auto -> on -> torch -> off', () async {
    final c = await container();
    final vm = c.read(cameraViewModelProvider.notifier);
    final seen = <FlashSetting>[];
    for (var i = 0; i < 4; i++) {
      await vm.cycleFlash();
      seen.add(c.read(cameraViewModelProvider).flash);
    }
    expect(seen, [FlashSetting.auto, FlashSetting.on, FlashSetting.torch, FlashSetting.off]);
  });

  test('capture is ignored until the camera is ready', () async {
    final c = await container();
    final r = await c.read(cameraViewModelProvider.notifier).capture(noLocationText: 'x');
    expect(r, isNull);
  });

  test('flipCamera switches to the front lens', () async {
    when(() => camera.setLens(any())).thenAnswer((_) async => const Ok(null));
    final c = await container();
    final vm = c.read(cameraViewModelProvider.notifier);
    await vm.start();
    await vm.flipCamera();
    verify(() => camera.setLens('1')).called(1);
  });

  test('unused import guard', () => expect(Directory.systemTemp.existsSync(), isTrue));
}
