import 'package:gal/gal.dart';

import '../../../core/result/result.dart';
import '../domain/repositories/gallery_repository.dart';

/// Saves into the system gallery, album "TimestampCamera".
class DeviceGalleryRepositoryImpl implements DeviceGalleryRepository {
  static const album = 'TimestampCamera';

  @override
  Future<Result<void>> save(String path) async {
    try {
      if (!await Gal.hasPermission(toAlbum: true)) {
        final ok = await Gal.requestPermission(toAlbum: true);
        if (!ok) return const Err(Failure(FailureCode.permissionDenied));
      }
      if (path.toLowerCase().endsWith('.mp4')) {
        await Gal.putVideo(path, album: album);
      } else {
        await Gal.putImage(path, album: album);
      }
      return const Ok(null);
    } catch (e) {
      return guardResult<void>(() => throw e, code: FailureCode.saveFailed);
    }
  }
}
