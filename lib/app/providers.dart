import '../core/time/ntp_clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:native_camera/native_camera.dart' as nc;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/db/app_database.dart';
import '../features/camera/data/camera_repository_impl.dart';
import '../features/camera/data/light_meter_impl.dart';
import '../features/camera/data/photo_storage_impl.dart';
import '../features/camera/data/sharpness_scorer_impl.dart';
import '../features/camera/data/stability_repository_impl.dart';
import '../features/camera/domain/repositories/camera_repository.dart';
import '../features/camera/domain/repositories/support_repositories.dart';
import '../features/camera/domain/usecases/capture_photo.dart';
import '../features/camera/domain/usecases/record_video.dart';
import '../features/camera/domain/usecases/score_sharpness.dart';
import '../features/gallery/data/device_gallery_repository_impl.dart';
import '../features/gallery/data/photo_repository_impl.dart';
import '../features/gallery/domain/entities/photo_record.dart';
import '../features/gallery/domain/repositories/gallery_repository.dart';
import '../features/gallery/domain/usecases/save_to_gallery.dart';
import '../features/location/data/location_repository_impl.dart';
import '../features/location/domain/entities/location_info.dart';
import '../features/location/domain/repositories/location_repository.dart';
import '../features/location/domain/usecases/get_current_location.dart';
import '../features/settings/data/settings_repository_impl.dart';
import '../features/settings/domain/entities/app_settings.dart';
import '../features/settings/domain/repositories/settings_repository.dart';
import '../features/watermark/domain/entities/watermark_config.dart';
import '../features/watermark/domain/entities/watermark_profile.dart';
import '../features/watermark/data/minimap_repository_impl.dart';
import '../features/watermark/domain/repositories/minimap_repository.dart';
import '../features/watermark/domain/usecases/apply_watermark.dart';

// ---- Infrastructure (overridden in tests) ----

/// Must be overridden in main() with the loaded instance.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError());

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

// ---- Repositories ----

final settingsRepositoryProvider =
    Provider<SettingsRepository>((ref) => SettingsRepositoryImpl(ref.watch(sharedPreferencesProvider)));

final nativeCameraProvider = Provider<nc.NativeCamera>((ref) => nc.MethodChannelNativeCamera());

final cameraRepositoryProvider = Provider<CameraRepository>((ref) => CameraRepositoryImpl(
      ref.watch(nativeCameraProvider),
      () async => (await getTemporaryDirectory()).path,
    ));

final stabilityRepositoryProvider = Provider<StabilityRepository>((ref) {
  final repo = StabilityRepositoryImpl();
  ref.onDispose(repo.dispose);
  return repo;
});

final lightMeterProvider = Provider<LightMeter>((ref) => LightMeterImpl());
final photoStorageProvider = Provider<PhotoStorage>((ref) => PhotoStorageImpl());
final photoRepositoryProvider = Provider<PhotoRepository>((ref) => PhotoRepositoryImpl(ref.watch(appDatabaseProvider)));
final deviceGalleryProvider = Provider<DeviceGalleryRepository>((ref) => DeviceGalleryRepositoryImpl());
final locationRepositoryProvider = Provider<LocationRepository>((ref) => LocationRepositoryImpl());
final addressRepositoryProvider = Provider<AddressRepository>((ref) => AddressRepositoryImpl());
final headingRepositoryProvider = Provider<HeadingRepository>((ref) => HeadingRepositoryImpl());

// ---- Use cases ----

final saveToGalleryProvider = Provider((ref) => SaveToGallery(ref.watch(deviceGalleryProvider)));
final getCurrentLocationProvider = Provider((ref) => GetCurrentLocation(ref.watch(locationRepositoryProvider)));
final scoreSharpnessProvider = Provider((ref) => ScoreSharpness(SharpnessScorerImpl()));
final minimapRepositoryProvider = Provider<MinimapRepository>((ref) => MinimapRepositoryImpl());
final applyWatermarkProvider = Provider((ref) => ApplyWatermark(ref.watch(cameraRepositoryProvider), ref.watch(minimapRepositoryProvider)));

final capturePhotoProvider = Provider((ref) => CapturePhoto(
      camera: ref.watch(cameraRepositoryProvider),
      stability: ref.watch(stabilityRepositoryProvider),
      lightMeter: ref.watch(lightMeterProvider),
      scoreSharpness: ref.watch(scoreSharpnessProvider),
      applyWatermark: ref.watch(applyWatermarkProvider),
      storage: ref.watch(photoStorageProvider),
      photos: ref.watch(photoRepositoryProvider),
      location: ref.watch(locationRepositoryProvider),
      address: ref.watch(addressRepositoryProvider),
      headings: ref.watch(headingRepositoryProvider),
      clock: ref.watch(ntpClockProvider).now,
    ));

final recordVideoProvider = Provider((ref) => RecordVideo(
      camera: ref.watch(cameraRepositoryProvider),
      storage: ref.watch(photoStorageProvider),
      photos: ref.watch(photoRepositoryProvider),
      location: ref.watch(locationRepositoryProvider),
      address: ref.watch(addressRepositoryProvider),
    ));

// ---- State ----

class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.watch(settingsRepositoryProvider).loadSettings();

  Future<void> update(AppSettings Function(AppSettings s) change) async {
    state = change(state);
    await ref.read(settingsRepositoryProvider).saveSettings(state);
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);

class WatermarkNotifier extends Notifier<WatermarkConfig> {
  @override
  WatermarkConfig build() => ref.watch(settingsRepositoryProvider).loadWatermark();

  Future<void> set(WatermarkConfig config) async {
    state = config;
    await ref.read(settingsRepositoryProvider).saveWatermark(config);
    // Edits made while a profile is active are saved into that profile.
    await ref.read(profilesProvider.notifier).syncActive(config);
  }
}

final watermarkProvider = NotifierProvider<WatermarkNotifier, WatermarkConfig>(WatermarkNotifier.new);

class ProfilesNotifier extends Notifier<WatermarkProfiles> {
  @override
  WatermarkProfiles build() => ref.watch(settingsRepositoryProvider).loadProfiles();

  Future<void> _put(WatermarkProfiles next) async {
    state = next;
    await ref.read(settingsRepositoryProvider).saveProfiles(next);
  }

  /// Saves the current watermark as a new profile and makes it active.
  Future<void> create(String name) async {
    final p = WatermarkProfile(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name.trim(),
      config: ref.read(watermarkProvider),
    );
    await _put(WatermarkProfiles(profiles: [...state.profiles, p], activeId: p.id));
  }

  /// Applies a profile's settings to the live watermark; returns its config.
  Future<WatermarkConfig?> select(String id) async {
    final p = state.profiles.where((e) => e.id == id).firstOrNull;
    if (p == null) return null;
    state = WatermarkProfiles(profiles: state.profiles, activeId: id);
    await ref.read(settingsRepositoryProvider).saveProfiles(state);
    await ref.read(watermarkProvider.notifier).set(p.config);
    return p.config;
  }

  Future<void> rename(String id, String name) => _put(WatermarkProfiles(
        profiles: [for (final p in state.profiles) p.id == id ? p.copyWith(name: name.trim()) : p],
        activeId: state.activeId,
      ));

  Future<void> delete(String id) => _put(WatermarkProfiles(
        profiles: state.profiles.where((p) => p.id != id).toList(),
        activeId: state.activeId == id ? null : state.activeId,
      ));

  Future<void> syncActive(WatermarkConfig config) async {
    final id = state.activeId;
    if (id == null) return;
    await _put(WatermarkProfiles(
      profiles: [for (final p in state.profiles) p.id == id ? p.copyWith(config: config) : p],
      activeId: id,
    ));
  }
}

final profilesProvider = NotifierProvider<ProfilesNotifier, WatermarkProfiles>(ProfilesNotifier.new);

class QuickNotesNotifier extends Notifier<List<String>> {
  @override
  List<String> build() => ref.watch(settingsRepositoryProvider).loadQuickNotes();

  Future<void> _put(List<String> next) async {
    state = next;
    await ref.read(settingsRepositoryProvider).saveQuickNotes(next);
  }

  Future<void> add(String note) {
    final n = note.trim();
    if (n.isEmpty || state.contains(n)) return Future.value();
    return _put([...state, n]);
  }

  Future<void> remove(String note) => _put(state.where((e) => e != note).toList());
}

final quickNotesProvider = NotifierProvider<QuickNotesNotifier, List<String>>(QuickNotesNotifier.new);

final photosProvider = StreamProvider<List<PhotoRecord>>((ref) => ref.watch(photoRepositoryProvider).watchAll());

/// Live GPS for the overlay and status chip.
final locationStreamProvider = StreamProvider.autoDispose<LocationResult>((ref) {
  final repo = ref.watch(locationRepositoryProvider);
  // Emit the one-shot fix first so the chip fills quickly.
  return (() async* {
    yield await repo.current(timeout: const Duration(seconds: 4));
    yield* repo.watch();
  })();
});

final headingStreamProvider =
    StreamProvider.autoDispose<double>((ref) => ref.watch(headingRepositoryProvider).headings);

final motionStreamProvider = StreamProvider.autoDispose<double>((ref) => ref.watch(stabilityRepositoryProvider).motion);

/// Network-corrected clock. Offset is refreshed in the background only.
final ntpClockProvider = Provider<NtpClock>((ref) => NtpClock());

/// Syncs (or resets) the clock whenever the setting changes. Watched by the app root.
final ntpSyncProvider = FutureProvider<bool>((ref) async {
  final enabled = ref.watch(settingsProvider.select((s) => s.ntpEnabled));
  final clock = ref.read(ntpClockProvider);
  if (!enabled) {
    clock.reset();
    return false;
  }
  return clock.sync();
});

/// Keeps map tiles for the current spot cached while the preview is open, so
/// the capture itself never needs the network. Does nothing unless the mini-map
/// and its online option are both on.
final minimapPrefetcherProvider = Provider<void>((ref) {
  final settings = ref.watch(settingsProvider);
  final wm = ref.watch(watermarkProvider);
  if (!wm.minimap || !settings.minimapOnline) return;
  ref.listen(locationStreamProvider, (_, next) {
    final info = next.value?.info;
    if (info != null) ref.read(minimapRepositoryProvider).prefetch(info);
  }, fireImmediately: true);
});
