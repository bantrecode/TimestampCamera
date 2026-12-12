import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/camera/presentation/camera_screen.dart';
import '../features/gallery/domain/entities/photo_record.dart';
import '../features/gallery/presentation/gallery_screen.dart';
import '../features/gallery/presentation/photo_view_screen.dart';
import '../features/inventory/presentation/device_log_detail_screen.dart';
import '../features/inventory/presentation/device_logs_screen.dart';
import '../features/inventory/presentation/scan_info_screen.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/settings/presentation/about_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/watermark/presentation/watermark_editor_screen.dart';
import 'providers.dart';

abstract final class AppRoutes {
  static const onboarding = '/onboarding';
  static const camera = '/';
  static const view = '/view';
  static const gallery = '/gallery';
  static const settings = '/settings';
  static const watermark = '/settings/watermark';
  static const about = '/settings/about';
  static const scan = '/scan';
  static const deviceLogs = '/device-logs';
  static const deviceLogDetail = '/device-logs/detail';
}

/// Arguments for the device-scan screen. [continuous] returns to the camera after adding a row.
class ScanArgs {
  const ScanArgs(this.record, {this.continuous = false});
  final PhotoRecord record;
  final bool continuous;
}

/// Arguments for [PhotoViewScreen].
class ViewArgs {
  const ViewArgs({required this.record, this.blurry = false, this.lowLight = false, this.justCaptured = false, this.saved = false});
  final PhotoRecord record;
  final bool blurry;
  final bool lowLight;
  final bool justCaptured;
  final bool saved;
}

final routerProvider = Provider<GoRouter>((ref) {
  final done = ref.read(settingsProvider).onboardingDone;
  return GoRouter(
    initialLocation: done ? AppRoutes.camera : AppRoutes.onboarding,
    routes: [
      GoRoute(path: AppRoutes.onboarding, builder: (_, _) => const OnboardingScreen()),
      GoRoute(path: AppRoutes.camera, builder: (_, _) => const CameraScreen()),
      GoRoute(path: AppRoutes.view, builder: (_, s) => PhotoViewScreen(args: s.extra! as ViewArgs)),
      GoRoute(path: AppRoutes.gallery, builder: (_, _) => const GalleryScreen()),
      GoRoute(path: AppRoutes.settings, builder: (_, _) => const SettingsScreen()),
      GoRoute(path: AppRoutes.watermark, builder: (_, _) => const WatermarkEditorScreen()),
      GoRoute(path: AppRoutes.about, builder: (_, _) => const AboutScreen()),
      GoRoute(path: AppRoutes.scan, builder: (_, s) => ScanInfoScreen(args: s.extra! as ScanArgs)),
      GoRoute(path: AppRoutes.deviceLogs, builder: (_, _) => const DeviceLogsScreen()),
      GoRoute(path: AppRoutes.deviceLogDetail, builder: (_, s) => DeviceLogDetailScreen(name: s.extra! as String)),
    ],
  );
});
