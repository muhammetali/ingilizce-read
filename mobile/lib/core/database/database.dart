import 'package:api_client/api_client.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/content/catalog_store.dart';
import 'package:litline/core/database/converters.dart';
import 'package:litline/core/database/database.steps.dart';
import 'package:litline/core/database/full_phone.dart';
import 'package:litline/core/database/tables.dart';
import 'package:litline/core/network/content_client.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/progress/local_day.dart';
import 'package:litline/core/progress/progress_projector.dart';

part 'database.g.dart';

@DriftDatabase(
  tables: [
    CatalogState,
    CatalogFiles,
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
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    // One transaction for the steps and for what follows from them. An app that is closed half way finds the database
    // of the old version at its next start and does all of it again: nothing is owed that the phone could forget.
    onUpgrade: (migrator, from, to) => transaction(() async {
      await _steps(migrator, from, to);
      // With the tables of this version. A phone always comes here; only the tests of the steps stop earlier.
      if (to == schemaVersion) await workOutAgain();
    }),
    beforeOpen: (details) => customStatement('PRAGMA foreign_keys = ON'),
  );

  /// What each version changes in the tables. The catalogs and the progress are never carried over here: they are
  /// worked out again after the last step. Only the files of the catalogs have to stay, for that to be possible.
  OnUpgrade get _steps => stepByStep(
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
      // No catalog could be read again then, so none had to stay.
      await migrator.deleteTable(schema.catalogState.actualTableName);
      await migrator.createTable(schema.catalogState);
    },
    from3To4: (migrator, schema) => migrator.createTable(schema.lastInterstitial),
    // Up to version 4 the files of the catalogs were not kept, so those catalogs cannot be read again.
    from4To5: (migrator, schema) => migrator.createTable(schema.catalogFiles),
  );

  /// Works out again everything that follows from what the phone keeps, as this version of the app reads it: the
  /// catalogs from their files, the progress from the events. An older version may have left out what this one needs.
  Future<void> workOutAgain() => transaction(() async {
    final files = await select(catalogFiles).get();
    final known = {for (final state in await select(catalogState).get()) state.course: state};
    await forgetCatalogs();
    final store = CatalogStore(this);
    for (final CatalogFileRow(:course, :body) in files) {
      final state = known[course];
      if (state == null) continue;
      try {
        await store.replace(
          readPublished(course, body, CatalogManifest.fromJson),
          manifestSha256: state.manifestSha256,
          fetchedAt: state.fetchedAt,
          file: body,
        );
      } on Failure catch (failure) {
        // This version cannot make a catalog of the file. The stories inside the app and the server bring another
        // one, and nothing that was downloaded goes meanwhile. Whatever else goes wrong stops the whole work.
        if (failure is! IntegrityFailure && failure is! UnsupportedSchemaFailure) rethrow;
      }
    }
    await ProgressProjector(this).rebuild();
  });

  /// Throws the catalogs away, not the files of the stories and not the progress.
  Future<void> forgetCatalogs() => transaction(() async {
    for (final table in <TableInfo<Table, Object?>>[stories, units, levels, voices, catalogState, catalogFiles]) {
      await delete(table).go();
    }
  });
}

final databaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});
