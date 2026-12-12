import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'netfuse_db.g.dart';

/// Daily per-link usage counters (Prompt 12).
/// Upsert rule: bridge emits a running total for today -> store max(existing, reported).
class UsageDaily extends Table {
  TextColumn get linkId => text()();
  DateTimeColumn get day => dateTime()(); // local midnight
  IntColumn get bytesDown => integer()();
  IntColumn get bytesUp => integer()();

  @override
  Set<Column<Object>> get primaryKey => {linkId, day};
}

class SessionLog extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get startedAt => dateTime()();
  IntColumn get durationSec => integer()();
  TextColumn get perLinkJson => text()(); // {linkId: bytes}, no addresses
  RealColumn get avgDownMbps => real()();
}

class ErrorLogTable extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get code => text()();
  TextColumn get severity => text()();
  TextColumn get contextJson => text()();
  DateTimeColumn get createdAt => dateTime()();
}

/// Persisted On-Device Boost downloads & recent streams (survives restarts & stays
/// browsable while VPS / VPN mode is active).
class BoostJobs extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get kind => text()();
  TextColumn get status => text()();
  TextColumn get sourceUrl => text()();
  TextColumn get localPath => text().nullable()();
  TextColumn get publicUri => text().nullable()();
  TextColumn get streamUrl => text().nullable()();
  IntColumn get totalBytes => integer().withDefault(const Constant(0))();
  IntColumn get downloadedBytes => integer().withDefault(const Constant(0))();
  BoolColumn get allowCellular =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get seedOnWifi => boolean().withDefault(const Constant(false))();
  BoolColumn get keepOffline => boolean().withDefault(const Constant(true))();
  TextColumn get errorCode => text().nullable()();
  IntColumn get createdAtMs => integer()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(tables: [UsageDaily, SessionLog, ErrorLogTable, BoostJobs])
class NetFuseDb extends _$NetFuseDb {
  NetFuseDb([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(boostJobs);
      }
    },
  );

  static DateTime localMidnight(DateTime dt) =>
      DateTime(dt.year, dt.month, dt.day);

  /// Upserts today's running usage total keeping max(existing, reported) — never double-adds.
  Future<void> upsertUsageMax({
    required String linkId,
    required DateTime at,
    required int bytesDown,
    required int bytesUp,
  }) async {
    final day = localMidnight(at);
    final existing =
        await (select(usageDaily)
              ..where((t) => t.linkId.equals(linkId) & t.day.equals(day)))
            .getSingleOrNull();
    if (existing == null) {
      await into(usageDaily).insert(
        UsageDailyCompanion.insert(
          linkId: linkId,
          day: day,
          bytesDown: bytesDown,
          bytesUp: bytesUp,
        ),
      );
    } else {
      final nextDown = bytesDown > existing.bytesDown
          ? bytesDown
          : existing.bytesDown;
      final nextUp = bytesUp > existing.bytesUp ? bytesUp : existing.bytesUp;
      await (update(
        usageDaily,
      )..where((t) => t.linkId.equals(linkId) & t.day.equals(day))).write(
        UsageDailyCompanion(bytesDown: Value(nextDown), bytesUp: Value(nextUp)),
      );
    }
  }

  /// Queries last [days] days of per-link usage.
  Future<List<UsageDailyData>> queryRecentDays(int days, {DateTime? now}) {
    final today = localMidnight(now ?? DateTime.now());
    final cutoff = today.subtract(Duration(days: days - 1));
    return (select(usageDaily)
          ..where((t) => t.day.isBiggerOrEqualValue(cutoff))
          ..orderBy([(t) => OrderingTerm.asc(t.day)]))
        .get();
  }

  /// Inserts an error row and enforces 50-row retention cap.
  Future<void> recordErrorRow({
    required String code,
    required String severity,
    required String contextJson,
    DateTime? at,
  }) async {
    await into(errorLogTable).insert(
      ErrorLogTableCompanion.insert(
        code: code,
        severity: severity,
        contextJson: contextJson,
        createdAt: at ?? DateTime.now(),
      ),
    );
    final all = await (select(
      errorLogTable,
    )..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).get();
    if (all.length > 50) {
      final toDelete = all.sublist(50).map((r) => r.id).toList();
      await (delete(errorLogTable)..where((t) => t.id.isIn(toDelete))).go();
    }
  }

  Future<void> upsertBoostJob(BoostJobsCompanion entry) async {
    await into(boostJobs).insertOnConflictUpdate(entry);
  }

  Future<List<BoostJob>> queryBoostJobs() {
    return (select(
      boostJobs,
    )..orderBy([(t) => OrderingTerm.desc(t.createdAtMs)])).get();
  }

  Future<void> deleteBoostJob(String id) async {
    await (delete(boostJobs)..where((t) => t.id.equals(id))).go();
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'netfuse.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
