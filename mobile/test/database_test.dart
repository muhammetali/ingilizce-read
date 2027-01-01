import 'dart:convert';
import 'dart:io';

import 'package:api_client/api_client.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/tables.dart';
import 'package:litline/core/progress/local_day.dart';
import 'package:litline/core/progress/review_scheduler.dart';

void main() {
  late AppDatabase database;
  setUp(() => database = AppDatabase(NativeDatabase.memory()));
  tearDown(() => database.close());

  final moment = DateTime.utc(2027, 1, 2, 3, 4, 5, 678);
  EventsCompanion event(String uuid, {EventType type = EventType.wordTapped}) => EventsCompanion.insert(
    uuid: uuid,
    type: type,
    course: 'en-tr',
    payload: const {'sentence': 1, 'lexeme': null},
    occurredAt: moment,
    localDay: const LocalDay.stored('2027-01-02'),
    appBuild: 1,
  );

  group('the event log', () {
    test('gives back what was written', () async {
      await database.into(database.events).insert(event('a'));
      final row = await database.select(database.events).getSingle();
      expect(row.type, EventType.wordTapped);
      expect(row.payload, {'sentence': 1, 'lexeme': null});
      expect(row.occurredAt, moment);
      expect(row.storyId, isNull);
    });

    test('refuses to change or delete an event', () async {
      await database.into(database.events).insert(event('a'));
      final refused = throwsA(predicate((error) => '$error'.contains('an event is never')));
      await expectLater(
        database.update(database.events).write(const EventsCompanion(localDay: Value(LocalDay.stored('2027-01-03')))),
        refused,
      );
      await expectLater(database.delete(database.events).go(), refused);
      expect((await database.select(database.events).getSingle()).localDay, '2027-01-02');
    });

    test('takes the same event only once', () async {
      await database.into(database.events).insert(event('a'));
      await expectLater(database.into(database.events).insert(event('a')), throwsException);
      expect(await database.select(database.events).get(), hasLength(1));
    });

    test('stores the names of the plan, which must never change', () async {
      for (final type in EventType.values) {
        await database.into(database.events).insert(event(type.name, type: type));
      }
      final stored = await database.customSelect('SELECT type FROM events ORDER BY id').get();
      expect(stored.map((row) => row.read<String>('type')), [
        'onboarding_completed',
        'level_changed',
        'level_kept',
        'daily_goal_changed',
        'story_opened',
        'sentence_finished',
        'word_tapped',
        'translation_revealed',
        'story_completed',
        'quiz_answered',
        'quiz_completed',
        'review_answered',
        'active_time',
      ]);
    });
  });

  group('the catalog', () {
    final catalog = CatalogManifest.fromJson(
      jsonDecode(File('../contracts/samples/catalog.json').readAsStringSync()) as Map<String, Object?>,
    );
    final unit = catalog.units.single;
    final story = catalog.stories.single;

    Future<void> insertStory() => database
        .into(database.stories)
        .insert(
          StoriesCompanion.insert(
            id: story.id,
            unitId: unit.id,
            course: catalog.course,
            levelCode: story.level,
            sortOrder: story.order,
            title: story.title,
            titleSupport: story.titleSupport,
            wordCount: story.wordCount,
            sentenceCount: story.sentenceCount,
            durationMs: story.files.narrations.values.first.durationMs,
            newLexemes: story.newLexemes,
            files: story.files,
          ),
        );

    test('keeps the files of a story', () async {
      await database
          .into(database.units)
          .insert(
            UnitsCompanion.insert(
              id: unit.id,
              course: catalog.course,
              levelCode: unit.level,
              sortOrder: unit.order,
              title: unit.title,
              titleSupport: unit.titleSupport,
              summary: unit.summary,
            ),
          );
      await insertStory();
      final row = await database.select(database.stories).getSingle();
      expect(row.files.toJson(), story.files.toJson());
      expect(row.newLexemes, ['get|VERB', 'bus|NOUN']);
    });

    test('has no story without its unit', () async {
      await expectLater(insertStory(), throwsException);
    });
  });

  test('a file without a voice is stored once', () async {
    Future<void> insert(String sha256) => database
        .into(database.downloads)
        .insertOnConflictUpdate(
          DownloadsCompanion.insert(
            storyId: 's',
            kind: DownloadKind.base,
            sha256: sha256,
            name: '$sha256.json',
            bytes: 1,
          ),
        );
    await insert('x');
    await insert('y');
    expect((await database.select(database.downloads).getSingle()).sha256, 'y');
  });

  test('a word is in one of the boxes of the review or learned, and nowhere else', () async {
    Future<void> insert(int box) => database
        .into(database.lexemeState)
        .insert(
          LexemeStateCompanion.insert(
            course: 'en-tr',
            lexeme: 'bus|NOUN $box',
            box: box,
            dueDay: const Value(LocalDay.stored('2027-01-03')),
            storyId: 's',
            sentenceIndex: 0,
            tokenIndex: 4,
            sentenceText: 'Deniz gets on the bus.',
            tokenStart: 18,
            tokenEnd: 21,
            contextGloss: 'otobüs',
            lexemeGloss: 'otobüs',
            firstSeenAt: moment,
          ),
        );
    // The table says it in numbers of its own; here they are held to the list of the boxes.
    await insert(1);
    await insert(BoxScheduler.learned);
    for (final box in [0, BoxScheduler.learned + 1]) {
      await expectLater(insert(box), throwsException, reason: '$box');
    }
  });

  test('the schema of this version is saved for the migrations to come', () async {
    final version = database.schemaVersion;
    final saved = jsonDecode(File('drift_schemas/app_database/drift_schema_v$version.json').readAsStringSync()) as Map;
    final names = {
      for (final entity in (saved['entities'] as List).cast<Map<Object?, Object?>>())
        (entity['data']! as Map<Object?, Object?>)['name'],
    };
    expect(names, {for (final entity in database.allSchemaEntities) entity.entityName});
  });
}
