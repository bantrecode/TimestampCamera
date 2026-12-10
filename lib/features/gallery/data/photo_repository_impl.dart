import 'package:drift/drift.dart';

import '../../../core/db/app_database.dart';
import '../domain/entities/photo_record.dart';
import '../domain/repositories/gallery_repository.dart';

class PhotoRepositoryImpl implements PhotoRepository {
  PhotoRepositoryImpl(this._db);
  final AppDatabase _db;

  PhotoRecord _map(Photo r) => PhotoRecord(
        id: r.id,
        path: r.path,
        originalPath: r.originalPath,
        takenAt: r.takenAt,
        latitude: r.latitude,
        longitude: r.longitude,
        accuracyMeters: r.accuracyMeters,
        address: r.address,
        isMockLocation: r.isMockLocation,
        width: r.width,
        height: r.height,
        sizeBytes: r.sizeBytes,
        sharpness: r.sharpness,
        note: r.note,
        isVideo: r.isVideo,
        durationMs: r.durationMs,
        thumbPath: r.thumbPath,
        sha256: r.sha256,
      );

  @override
  Stream<List<PhotoRecord>> watchAll() {
    final q = _db.select(_db.photos)..orderBy([(t) => OrderingTerm.desc(t.takenAt)]);
    return q.watch().map((rows) => rows.map(_map).toList());
  }

  @override
  Future<PhotoRecord> insert(PhotoRecord r) async {
    final id = await _db.into(_db.photos).insert(PhotosCompanion.insert(
          path: r.path,
          originalPath: Value(r.originalPath),
          takenAt: r.takenAt,
          latitude: Value(r.latitude),
          longitude: Value(r.longitude),
          accuracyMeters: Value(r.accuracyMeters),
          address: Value(r.address),
          isMockLocation: Value(r.isMockLocation),
          width: Value(r.width),
          height: Value(r.height),
          sizeBytes: Value(r.sizeBytes),
          sharpness: Value(r.sharpness),
          note: Value(r.note),
          isVideo: Value(r.isVideo),
          durationMs: Value(r.durationMs),
          thumbPath: Value(r.thumbPath),
          sha256: Value(r.sha256),
        ));
    return r.copyWith(id: id);
  }

  @override
  Future<void> delete(PhotoRecord record) async {
    if (record.id == null) return;
    await (_db.delete(_db.photos)..where((t) => t.id.equals(record.id!))).go();
  }

  @override
  Future<PhotoRecord> updatePath(PhotoRecord record, String newPath) async {
    if (record.id != null) {
      await (_db.update(_db.photos)..where((t) => t.id.equals(record.id!))).write(PhotosCompanion(path: Value(newPath)));
    }
    return record.copyWith(path: newPath);
  }
}
