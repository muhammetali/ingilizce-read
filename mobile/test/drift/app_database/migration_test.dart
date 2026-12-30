import 'package:drift/drift.dart' hide isNull;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/tables.dart' show EventType, StoryState;

import 'generated/schema.dart';
import 'generated/schema_v1.dart' as v1;

/// Phones skip versions, so every saved schema has to reach every later one.
void main() {
  // Every test opens a database of its own.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final verifier = SchemaVerifier(GeneratedHelper());

  const versions = GeneratedHelper.versions;
  for (final from in versions) {
    for (final to in versions.where((version) => version > from)) {
      test('version $from becomes version $to', () async {
        final schema = await verifier.schemaAt(from);
        final database = AppDatabase(schema.newConnection());
        addTearDown(database.close);
        await verifier.migrateAndValidate(database, to);
      });
    }
  }

  test('from 1: progress, choices and files stay; the catalog is fetched again with its voices', () async {
    final schema = await verifier.schemaAt(1);
    final old = v1.DatabaseAtV1(schema.newConnection());
    await old.batch((batch) {
      batch
        ..insert(
          old.events,
          v1.EventsCompanion.insert(
            uuid: 'a',
            type: 'story_opened',
            course: 'en-tr',
            storyId: const Value('s'),
            payload: '{}',
            occurredAt: 1,
            localDay: '2026-12-30',
            appBuild: 1,
          ),
        )
        ..insert(old.storyProgress, v1.StoryProgressCompanion.insert(storyId: 's', state: 'completed'))
        ..insert(old.settings, v1.SettingsCompanion.insert(key: 'theme', value: 'straw'))
        ..insert(
          old.downloads,
          v1.DownloadsCompanion.insert(
            storyId: 's',
            kind: 'base',
            sha256: 'x',
            localPath: 'x.json',
            bytes: 1,
            state: 'done',
            updatedAt: 1,
          ),
        )
        ..insert(
          old.catalogState,
          v1.CatalogStateCompanion.insert(course: 'en-tr', version: 1, manifestSha256: 'x', fetchedAt: 1),
        )
        ..insert(
          old.levels,
          v1.LevelsCompanion.insert(
            course: 'en-tr',
            code: 'A1',
            sortOrder: 1,
            title: 't',
            description: 'd',
            sample: 's',
          ),
        );
    });
    await old.close();

    final database = AppDatabase(schema.newConnection());
    addTearDown(database.close);
    expect((await database.select(database.events).getSingle()).type, EventType.storyOpened);
    final progress = await database.select(database.storyProgress).getSingle();
    expect((progress.state, progress.openedAt), (StoryState.completed, null));
    expect((await database.select(database.settings).getSingle()).value, 'straw');
    expect(await database.select(database.downloads).get(), hasLength(1));
    expect(await database.select(database.catalogState).get(), isEmpty);
    expect(await database.select(database.levels).get(), isEmpty);
  });
}
