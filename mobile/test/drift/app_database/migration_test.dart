import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart' show NativeDatabase, SqliteException;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/tables.dart' show StoryState;
import 'package:litline/core/progress/progress_event.dart';

import 'generated/schema.dart';
import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v4.dart' as v4;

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

  test('an update that was stopped half way is made again at the next start', () async {
    // The newest step, from the version before it.
    final schema = await verifier.schemaAt(versions[versions.length - 2]);
    for (final (id, type, payload) in [
      (1, 'story_opened', '{}'),
      (2, 'story_completed', '{"mode":"listen","seconds":60}'),
    ]) {
      schema.rawDatabase.execute(
        'INSERT INTO events (uuid, type, course, story_id, payload, occurred_at, local_day, app_build) '
        "VALUES ('$id', '$type', 'en-tr', 's', '$payload', $id, '2026-12-30', 1)",
      );
    }
    int version() => schema.rawDatabase.select('PRAGMA user_version').single.values.single! as int;
    final before = version();

    // The phone is switched off while the progress is worked out again. Nothing that runs while a database is opened
    // can be stopped from Dart, so SQLite refuses the row.
    schema.rawDatabase.execute(
      "CREATE TRIGGER stopped BEFORE INSERT ON story_progress BEGIN SELECT RAISE(ABORT, 'stopped'); END",
    );
    final stopped = AppDatabase(schema.newConnection());
    await expectLater(stopped.select(stopped.events).get(), throwsA(isA<SqliteException>()));
    await stopped.close();
    expect(version(), before, reason: 'nothing of the update is there');
    schema.rawDatabase.execute('DROP TRIGGER stopped');

    final database = AppDatabase(schema.newConnection());
    addTearDown(database.close);
    expect((await database.select(database.storyProgress).getSingle()).state, StoryState.completed);
    expect((await database.select(database.dailyActivity).getSingle()).storiesCompleted, 1);
    expect(version(), database.schemaVersion);
  });

  test('from 4, the version in the shops: what the reader did, chose and downloaded stays', () async {
    final schema = await verifier.schemaAt(4);
    final old = v4.DatabaseAtV4(schema.newConnection());
    var number = 0;
    v4.EventsCompanion event(ProgressEvent event) => v4.EventsCompanion.insert(
      uuid: '${++number}',
      type: event.type.code,
      course: 'en-tr',
      storyId: Value(event.storyId),
      payload: jsonEncode(event.payload),
      occurredAt: number,
      localDay: '2026-12-30',
      appBuild: 1,
    );
    const word = MetWord(
      lexeme: 'bus|NOUN',
      sentence: 0,
      token: 4,
      sentenceText: 'Deniz gets on the bus.',
      tokenStart: 18,
      tokenEnd: 21,
      contextGloss: 'otobüs',
      lexemeGloss: 'otobüs',
    );
    v4.DownloadsCompanion download(String story) =>
        v4.DownloadsCompanion.insert(storyId: story, kind: 'base', sha256: story, name: 'base-$story.json', bytes: 10);
    await old.batch((batch) {
      batch
        ..insertAll(old.events, [
          event(const StoryOpened('s')),
          event(const WordTapped('s', sentence: 0, token: 4, word: word)),
          event(const StoryCompleted('s', mode: ReadingMode.listen, seconds: 60)),
          event(const StoryCompleted('s', mode: ReadingMode.reread, seconds: 40)),
          event(const QuizCompleted('s', correct: 4, total: 5)),
          event(const ActiveTime(seconds: 100, screen: ActiveScreen.reader, storyId: 's')),
        ])
        // What version 4 made of them is not trusted: it is worked out again.
        ..insert(old.storyProgress, v4.StoryProgressCompanion.insert(storyId: 's', state: 'in_progress'))
        ..insert(old.storyProgress, v4.StoryProgressCompanion.insert(storyId: 'never read', state: 'completed'))
        ..insert(old.dailyActivity, v4.DailyActivityCompanion.insert(localDay: '2026-12-30'))
        ..insert(old.settings, v4.SettingsCompanion.insert(key: 'theme', value: 'straw'))
        ..insert(old.lastInterstitial, v4.LastInterstitialCompanion.insert(shownAt: 5, storiesFinished: 1))
        ..insert(old.remoteConfigState, v4.RemoteConfigStateCompanion.insert(body: '{}', fetchedAt: 7))
        // One story of the catalog, and one that the catalog inside the next app will not know.
        ..insertAll(old.downloads, [download('s'), download('newer')])
        ..insert(
          old.catalogState,
          v4.CatalogStateCompanion.insert(
            course: 'en-tr',
            version: 15,
            learningLanguage: 'en',
            manifestSha256: 'x',
            fetchedAt: 1,
          ),
        )
        ..insert(
          old.levels,
          v4.LevelsCompanion.insert(
            course: 'en-tr',
            code: 'A1',
            sortOrder: 1,
            title: 't',
            description: 'd',
            sample: 's',
          ),
        )
        ..insert(
          old.voices,
          v4.VoicesCompanion.insert(
            course: 'en-tr',
            code: 'en-us-1',
            sortOrder: 0,
            name: 'n',
            gender: 'female',
            accent: 'a',
            isDefault: 1,
          ),
        )
        ..insert(
          old.units,
          v4.UnitsCompanion.insert(
            id: 'u',
            course: 'en-tr',
            levelCode: 'A1',
            sortOrder: 1,
            title: 't',
            titleSupport: 't',
            summary: 's',
          ),
        )
        ..insert(
          old.stories,
          v4.StoriesCompanion.insert(
            id: 's',
            unitId: 'u',
            course: 'en-tr',
            levelCode: 'A1',
            sortOrder: 1,
            title: 't',
            titleSupport: 't',
            wordCount: 5,
            sentenceCount: 1,
            durationMs: 1000,
            newLexemes: '[]',
            files: '{}',
          ),
        );
    });
    await old.close();

    final database = AppDatabase(schema.newConnection());
    addTearDown(database.close);
    expect(await database.select(database.events).get(), hasLength(6));
    expect((await database.select(database.settings).getSingle()).value, 'straw');
    expect((await database.select(database.lastInterstitial).getSingle()).storiesFinished, 1);
    expect((await database.select(database.remoteConfigState).getSingle()).body, '{}');
    expect({for (final row in await database.select(database.downloads).get()) row.storyId}, {'s', 'newer'});

    final progress = await database.select(database.storyProgress).getSingle();
    expect((progress.storyId, progress.state, progress.completedCount), ('s', StoryState.completed, 2));
    expect(progress.bestQuizRatio, 0.8);
    final day = await database.select(database.dailyActivity).getSingle();
    expect((day.storiesCompleted, day.activeSeconds), (1, 100));
    expect((await database.select(database.lexemeState).getSingle()).lexeme, 'bus|NOUN');

    // Version 4 did not keep the file of its catalog, so this one cannot read it again. The stories inside the app and
    // the server put a catalog there.
    final AppDatabase(:catalogState, :levels, :voices, :units, :stories) = database;
    for (final table in <TableInfo<Table, Object?>>[catalogState, levels, voices, units, stories]) {
      expect(await database.select(table).get(), isEmpty, reason: table.actualTableName);
    }
    expect(await database.select(database.catalogFiles).get(), isEmpty);
  });

  test('the update runs as on a phone: on a file, with SQLite at work in another isolate', () async {
    final folder = Directory.systemTemp.createTempSync('litline-update');
    addTearDown(() => folder.deleteSync(recursive: true));
    final file = File('${folder.path}/litline.sqlite');
    final old = v4.DatabaseAtV4(NativeDatabase(file));
    await old.batch((batch) {
      batch.insertAll(old.events, [
        for (final (index, type) in ['story_opened', 'story_completed'].indexed)
          v4.EventsCompanion.insert(
            uuid: type,
            type: type,
            course: 'en-tr',
            storyId: const Value('s'),
            payload: '{"mode": "listen", "seconds": 60}',
            occurredAt: index,
            localDay: '2026-12-30',
            appBuild: 1,
          ),
      ]);
    });
    await old.close();

    final database = AppDatabase(NativeDatabase.createInBackground(file));
    addTearDown(database.close);
    expect((await database.select(database.storyProgress).getSingle()).state, StoryState.completed);
    expect((await database.customSelect('PRAGMA user_version').getSingle()).data.values.single, database.schemaVersion);
    expect(await database.select(database.catalogFiles).get(), isEmpty);
  });

  test('from 1: progress and choices stay; the catalog is put there again with its voices', () async {
    final schema = await verifier.schemaAt(1);
    final old = v1.DatabaseAtV1(schema.newConnection());
    v1.EventsCompanion event(String type, String payload, int occurredAt) => v1.EventsCompanion.insert(
      uuid: type,
      type: type,
      course: 'en-tr',
      storyId: const Value('s'),
      payload: payload,
      occurredAt: occurredAt,
      localDay: '2026-12-30',
      appBuild: 1,
    );
    await old.batch((batch) {
      batch
        ..insert(old.events, event('story_opened', '{}', 1))
        ..insert(old.events, event('story_completed', '{"mode": "listen", "seconds": 60}', 2))
        ..insert(old.storyProgress, v1.StoryProgressCompanion.insert(storyId: 's', state: 'completed'))
        ..insert(old.settings, v1.SettingsCompanion.insert(key: 'theme', value: 'straw'))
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
    expect(await database.select(database.events).get(), hasLength(2));
    // Worked out again, with what version 1 did not know.
    final progress = await database.select(database.storyProgress).getSingle();
    expect((progress.state, progress.openedAt?.millisecondsSinceEpoch), (StoryState.completed, 1));
    expect((await database.select(database.settings).getSingle()).value, 'straw');
    expect(await database.select(database.catalogState).get(), isEmpty);
    expect(await database.select(database.levels).get(), isEmpty);
  });
}
