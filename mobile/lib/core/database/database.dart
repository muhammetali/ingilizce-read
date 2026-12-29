import 'package:api_client/api_client.dart';
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/database/converters.dart';
import 'package:litline/core/database/tables.dart';

part 'database.g.dart';

@DriftDatabase(
  tables: [
    CatalogState,
    Levels,
    Units,
    Stories,
    Downloads,
    Events,
    StoryProgress,
    LexemeState,
    DailyActivity,
    Settings,
  ],
  include: {'append_only.drift'},
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? driftDatabase(name: 'litline'));

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration =>
      MigrationStrategy(beforeOpen: (details) => customStatement('PRAGMA foreign_keys = ON'));
}

final databaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});
