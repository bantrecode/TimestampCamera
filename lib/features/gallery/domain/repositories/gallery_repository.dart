import '../../../../core/result/result.dart';
import '../entities/photo_record.dart';

/// In-app photo index (SQLite).
abstract class PhotoRepository {
  Stream<List<PhotoRecord>> watchAll();
  Future<PhotoRecord> insert(PhotoRecord record);
  Future<void> delete(PhotoRecord record);
  Future<PhotoRecord> updatePath(PhotoRecord record, String newPath);
}

/// The phone's system gallery.
abstract class DeviceGalleryRepository {
  /// Saves a copy into the "TimestampCamera" album.
  Future<Result<void>> save(String path);
}
