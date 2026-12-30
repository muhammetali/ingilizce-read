import 'package:api_client/api_client.dart';
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/database/converters.dart';
import 'package:litline/core/database/database.steps.dart';
import 'package:litline/core/database/tables.dart';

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
    Settings,
  ],
  include: {'append_only.drift'},
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? driftDatabase(name: 'litline'));

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: stepByStep(
      from1To2: (migrator, schema) async {
        await migrator.createTable(schema.voices);
        // Version 1 never downloaded anything.
        await migrator.deleteTable(schema.downloads.actualTableName);
        await migrator.createTable(schema.downloads);
        await migrator.createTable(schema.remoteConfigState);
        await migrator.addColumn(schema.storyProgress, schema.storyProgress.openedAt);
      },
    ),
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      // Written by an older version, which may have left out what this one reads. It is put there again.
      if (details.hadUpgrade) await forgetCatalogs();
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
