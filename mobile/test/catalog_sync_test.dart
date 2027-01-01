import 'dart:convert';
import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:clock/clock.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/content/catalog_store.dart';
import 'package:litline/core/content/catalog_sync.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/tables.dart';
import 'package:litline/core/network/failures.dart';

import 'support/app.dart';
import 'support/fake_content.dart';

void main() {
  late FakeContent content;
  late ProviderContainer container;
  late AppDatabase database;
  setUp(() {
    content = FakeContent();
    container = appContainer(content);
    database = container.read(databaseProvider);
  });

  Future<Failure?> look() async {
    await container.read(catalogSyncProvider.notifier).again();
    return container.read(catalogSyncProvider).value;
  }

  Future<List<String>> titles() async => [
    for (final story in await database.select(database.stories).get()) story.title,
  ];

  test('the first look brings the whole catalog', () async {
    final hash = content.publish(catalog());
    final moment = DateTime.utc(2027, 2, 1, 12);
    await withClock(Clock.fixed(moment), () async => expect(await look(), isNull));

    final expected = CatalogManifest.fromJson(catalog());
    final state = await database.select(database.catalogState).getSingle();
    expect((state.course, state.version, state.manifestSha256), (course, expected.version, hash));
    expect(state.learningLanguage, expected.learningLanguage);
    expect(state.fetchedAt, moment);
    final levels = await database.select(database.levels).get();
    expect([for (final level in levels) level.code], [for (final level in expected.levels) level.code]);
    final voices = await (database.select(
      database.voices,
    )..orderBy([(voice) => OrderingTerm(expression: voice.sortOrder)])).get();
    expect(
      [for (final voice in voices) (voice.code, voice.gender, voice.isDefault)],
      [for (final voice in expected.voices) (voice.code, voice.gender.toJson(), voice.isDefault)],
    );
    final story = await database.select(database.stories).getSingle();
    final published = expected.stories.single;
    expect((story.id, story.unitId, story.levelCode), (published.id, published.unit, published.level));
    expect(story.files.toJson(), published.files.toJson());
    final voice = expected.voices.firstWhere((voice) => voice.isDefault).code;
    expect(story.durationMs, published.files.narrations[voice]!.durationMs);
  });

  group('the file of the catalog is kept as it came, and', () {
    Future<Uint8List?> kept() async => (await database.select(database.catalogFiles).getSingleOrNull())?.body;

    test('the next version of the app reads it again', () async {
      final hash = content.publish(content.stories(2));
      final moment = DateTime.utc(2027, 2, 1, 12);
      await withClock(Clock.fixed(moment), look);
      final published = content.files.entries.singleWhere((file) => file.key.contains(hash)).value;
      expect(await kept(), published);
      // Everything of the stories, in a form that can be compared.
      Future<List<String>> stories() async => [
        for (final story in await database.select(database.stories).get())
          jsonEncode([
            story.id,
            story.unitId,
            story.levelCode,
            story.sortOrder,
            story.title,
            story.titleSupport,
            story.wordCount,
            story.sentenceCount,
            story.durationMs,
            story.newLexemes,
            story.files.toJson(),
          ]),
      ];
      final before = await stories();
      expect(before, hasLength(2));

      // An older version left out what this one reads.
      await database.delete(database.voices).go();
      await (database.update(
        database.stories,
      )..where((story) => story.id.equals('story-2'))).write(const StoriesCompanion(title: Value('?')));
      content.broken = DioExceptionType.connectionError;
      await database.workOutAgain();
      expect(await stories(), before);
      expect(await database.select(database.voices).get(), isNotEmpty);
      final state = await database.select(database.catalogState).getSingle();
      expect((state.manifestSha256, state.fetchedAt), (hash, moment));
      expect(await kept(), published, reason: 'for the version after it');
      expect(content.asked, hasLength(2), reason: 'nothing was asked of the server for it');
    });

    test('a catalog that the next version cannot read is forgotten, with nothing else', () async {
      content.publish(content.stories(2));
      await look();
      await container.read(storyOpenerProvider).open('story-2');
      final downloads = await database.select(database.downloads).get();
      await (database.update(database.catalogFiles))
          .write(CatalogFilesCompanion(body: Value(utf8.encode('{"schema": 1, "course": "en-tr"}'))));
      await database.workOutAgain();
      expect(await titles(), isEmpty);
      expect(await database.select(database.catalogState).get(), isEmpty);
      expect(await kept(), isNull);
      expect(await database.select(database.downloads).get(), downloads);
      // The server brings it back, and the story is read from the files that stayed.
      content.asked.clear();
      expect(await look(), isNull);
      expect((await container.read(storyOpenerProvider).open('story-2')).pack.base.storyId, 'story-2');
      expect(content.manifestsRead, 1);
      expect(content.asked, hasLength(2));
    });

    test('a catalog that is no published file is not kept', () async {
      content.publish(content.stories(2));
      await look();
      final catalog = CatalogManifest.fromJson(content.stories(1));
      await container
          .read(catalogStoreProvider)
          .replace(catalog, manifestSha256: 'of the staff', fetchedAt: clock.now(), file: null);
      expect(await kept(), isNull);
      await database.workOutAgain();
      expect(await titles(), isEmpty);
    });
  });

  test('a catalog that does not hold together changes nothing', () async {
    content.publish(content.stories(1));
    await look();
    final broken = content.stories(2);
    ((broken['stories']! as List<Object?>).last! as Json)['unit'] = 'no such unit';
    final hash = content.publish(broken);
    expect(await look(), isA<IntegrityFailure>().having((failure) => failure.path, 'path', hash));
    expect(await titles(), hasLength(1));
  });

  test('the same catalog is not fetched again', () async {
    content.publish(catalog());
    await look();
    await look();
    expect(content.manifestsRead, 1);
  });

  test('looking again while a look is under way does not start another one', () async {
    content.publish(catalog());
    await Future.wait([look(), look(), look()]);
    expect(content.asked, hasLength(2));
  });

  test('a new version takes the place of the old one and leaves the progress alone', () async {
    content.publish(catalog());
    await look();
    final story = CatalogManifest.fromJson(catalog()).stories.single.id;
    await database
        .into(database.storyProgress)
        .insert(StoryProgressCompanion.insert(storyId: story, state: StoryState.completed));
    content.publish(
      catalog((json) {
        json['version'] = 9;
        storyOf(json)['title'] = 'The Right Bus';
      }),
    );
    expect(await look(), isNull);
    expect(await titles(), ['The Right Bus']);
    expect(await database.select(database.storyProgress).get(), hasLength(1));
  });

  test('the next story is the one after it in the course, up to the end of the level', () async {
    content.publish(
      catalog((json) {
        final unit = (json['units']! as List<Object?>).single! as Json;
        final story = storyOf(json);
        // The order counts, not the place in the file.
        final stories = [
          ('b1', 'second', 1),
          ('a2', 'first', 2),
          ('a1', 'first', 1),
          ('c1', 'other level', 1),
          ('b2', 'second', 2),
        ];
        json['units'] = [
          for (final (id, level, order) in [('second', 'A1', 2), ('first', 'A1', 1), ('other level', 'A2', 1)])
            {
              ...unit,
              'id': id,
              'level': level,
              'order': order,
              'stories': [
                for (final (story, unit, _) in stories)
                  if (unit == id) story,
              ],
            },
        ];
        json['stories'] = [
          for (final (id, unit, order) in stories)
            {...story, 'id': id, 'unit': unit, 'order': order, 'level': unit == 'other level' ? 'A2' : 'A1'},
        ];
      }),
    );
    await look();
    final store = container.read(catalogStoreProvider);
    expect((await store.firstStory(course))?.id, 'a1');
    final next = <String, String?>{};
    for (final story in await database.select(database.stories).get()) {
      next[story.id] = (await store.nextStory(story))?.id;
    }
    expect(next, {'a1': 'a2', 'a2': 'b1', 'b1': 'b2', 'b2': null, 'c1': null});
  });

  test('an earlier version is taken as well', () async {
    content.publish(catalog((json) => json['version'] = 9));
    await look();
    content.publish(catalog((json) => json['version'] = 8));
    await look();
    expect((await database.select(database.catalogState).getSingle()).version, 8);
  });

  test('another course on the phone keeps its catalog', () async {
    await database
        .into(database.levels)
        .insert(
          LevelsCompanion.insert(course: 'de-tr', code: 'A1', sortOrder: 1, title: 't', description: 'd', sample: 's'),
        );
    content.publish(catalog());
    await look();
    final kept = await (database.select(database.levels)..where((row) => row.course.equals('de-tr'))).get();
    expect(kept, hasLength(1));
  });

  group('the catalog of the phone stays when', () {
    setUp(() async {
      content.publish(catalog());
      await look();
      // Not tearDown: by then the database is closed.
      addTearDown(() async => expect(await titles(), ['The Wrong Bus']));
    });
    final other = catalog((json) => storyOf(json)['title'] = 'Other');

    test('there is no connection', () async {
      content
        ..publish(other)
        ..broken = DioExceptionType.connectionError;
      expect(await look(), isA<OfflineFailure>());
    });

    test('the file is not the published one', () async {
      content.publish(other, sha: '0' * 64);
      expect(await look(), isA<IntegrityFailure>());
    });

    test('the catalog is too new', () async {
      content.publish(catalog((json) => json['schema'] = publishedSchema + 1));
      expect(await look(), isA<UnsupportedSchemaFailure>());
      content.publish(other, schema: publishedSchema + 1);
      expect(await look(), isA<UnsupportedSchemaFailure>());
    });

    test('the catalog belongs to another course', () async {
      content.publish(catalog((json) => json['course'] = 'de-tr'));
      expect(await look(), isA<IntegrityFailure>());
    });

    test('writing the new one fails half way', () async {
      await database.customStatement(
        "CREATE TRIGGER full BEFORE INSERT ON stories BEGIN SELECT RAISE(ABORT, 'disk full'); END",
      );
      content.publish(other);
      await expectLater(look(), throwsA(predicate((error) => '$error'.contains('disk full'))));
    });
  });
}
