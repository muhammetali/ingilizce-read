import 'package:api_client/api_client.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/database/converters.dart';
import 'package:litline/core/database/database.steps.dart';
import 'package:litline/core/database/full_phone.dart';
import 'package:litline/core/database/tables.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/progress/local_day.dart';
import 'package:litline/core/progress/progress_projector.dart';

part 'database.g.dart';

@DriftDatabase(
  tables: [
    CatalogState,
    Levels,
    Voices,
    Units,
    Stories,
    Downloads,
    Events,
    StoryProgress,
    LexemeState,
    DailyActivity,
    RemoteConfigState,
    LastInterstitial,
    Settings,
  ],
  include: {'append_only.drift'},
)
class AppDatabase extends _$AppDatabase {
  /// Throws a [StorageFailure] for whatever cannot be written because the phone is full.
  AppDatabase([QueryExecutor? executor]) : super(_guarded(executor ?? driftDatabase(name: 'litline')));

  static QueryExecutor _guarded(QueryExecutor executor) => switch (executor) {
    // More than what runs the statements: its streams have to stay with it.
    final DatabaseConnection connection => connection.interceptWith(FullPhone()),
    _ => executor.interceptWith(FullPhone()),
  };

  /// Keeps nothing. Its streams end at once, without a timer that would outlive them.
  AppDatabase.inMemory() : this(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true));

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: stepByStep(
      from1To2: (migrator, schema) async {
        await migrator.createTable(schema.voices);
        // Version 1 never downloaded anything.
        await migrator.deleteTable(schema.downloads.actualTableName);
        await migrator.createTable(schema.downloads);
        await migrator.createTable(schema.remoteConfigState);
        await migrator.createIndex(schema.eventsByType);
        for (final table in <TableInfo<Table, Object?>>[schema.storyProgress, schema.lexemeState]) {
          await migrator.deleteTable(table.actualTableName);
          await migrator.createTable(table);
        }
      },
      from2To3: (migrator, schema) async {
        // It is empty after every step to a new version; see below.
        await migrator.deleteTable(schema.catalogState.actualTableName);
        await migrator.createTable(schema.catalogState);
      },
      from3To4: (migrator, schema) => migrator.createTable(schema.lastInterstitial),
    ),
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      if (details.hadUpgrade) {
        // Written by an older version, which may have left out what this one reads. The catalog is put there again,
        // and the progress follows from the events. A step to a new version never has to carry them over.
        await forgetCatalogs();
        await ProgressProjector(this).rebuild();
      }
    },
  );

  /// Throws the catalogs away, not the files of the stories and not the progress.
  Future<void> forgetCatalogs() => transaction(() async {
    for (final table in <TableInfo<Table, Object?>>[stories, units, levels, voices, catalogState]) {
      await delete(table).go();
    }
  });
}

final databaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});
