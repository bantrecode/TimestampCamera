import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

/// Photo metadata. Image bytes live in app storage, not in SQLite.
class Photos extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get path => text()();
  TextColumn get originalPath => text().nullable()();
  DateTimeColumn get takenAt => dateTime()();
  RealColumn get latitude => real().nullable()();
  RealColumn get longitude => real().nullable()();
  RealColumn get accuracyMeters => real().nullable()();
  TextColumn get address => text().nullable()();
  BoolColumn get isMockLocation => boolean().withDefault(const Constant(false))();
  IntColumn get width => integer().withDefault(const Constant(0))();
  IntColumn get height => integer().withDefault(const Constant(0))();
  IntColumn get sizeBytes => integer().withDefault(const Constant(0))();
  RealColumn get sharpness => real().nullable()();
  TextColumn get note => text().withDefault(const Constant(''))();
  BoolColumn get isVideo => boolean().withDefault(const Constant(false))();
  IntColumn get durationMs => integer().withDefault(const Constant(0))();
  TextColumn get thumbPath => text().nullable()();
  TextColumn get sha256 => text().nullable()();
}

@DriftDatabase(tables: [Photos])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? driftDatabase(name: 'timestamp_camera'));

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(photos, photos.isVideo);
            await m.addColumn(photos, photos.durationMs);
            await m.addColumn(photos, photos.thumbPath);
          }
          if (from < 3) {
            await m.addColumn(photos, photos.sha256);
          }
        },
      );
}
