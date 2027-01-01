import 'package:api_client/api_client.dart';
import 'package:clock/clock.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/app/start.dart';
import 'package:litline/core/content/catalog_store.dart';
import 'package:litline/core/content/catalog_sync.dart';
import 'package:litline/core/content/seed.dart';
import 'package:litline/core/content/seed_installer.dart';
import 'package:litline/core/content/stored_stories.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/progress_event.dart';

import 'support/app.dart';
import 'support/fake_content.dart';
import 'support/phone.dart';

void main() {
  late FakeContent content;
  late MemoryFiles files;
  setUp(() {
    content = FakeContent();
    files = MemoryFiles();
  });

  Future<List<StoryRow>> listed(ProviderContainer container) {
    final database = container.read(databaseProvider);
    return database.select(database.stories).get();
  }

  test('the first start without a network has the catalog and stories to read', () async {
    final seed = seedFrom(content, content.stories(seedStories + 1));
    content.broken = DioExceptionType.connectionError;
    final container = appContainer(content, files: files, seed: seed);
    await prepare(container);
    expect(await listed(container), hasLength(seedStories + 1));
    expect(content.asked, isEmpty);
    final opener = container.read(storyOpenerProvider);
    for (var number = 1; number <= seedStories; number++) {
      expect((await opener.open('story-$number')).pack.base.storyId, 'story-$number');
    }
    await expectLater(opener.open('story-${seedStories + 1}'), throwsA(isA<OfflineFailure>()));
  });

  test('the server then says what is new; the same catalog is not fetched', () async {
    final seed = seedFrom(content, content.stories(1));
    final container = appContainer(content, files: files, seed: seed);
    await prepare(container);
    await container.read(catalogSyncProvider.future);
    expect(content.asked, [catalogPointerPath(course)]);
    content.publish(content.stories(2));
    await container.read(catalogSyncProvider.notifier).again();
    expect(await listed(container), hasLength(2));
  });

  test('a phone that has a catalog keeps it', () async {
    final container = appContainer(content, files: files, seed: seedFrom(content, content.stories(1)));
    content.publish(content.stories(2));
    await container.read(catalogSyncProvider.future);
    await prepare(container);
    expect(await listed(container), hasLength(2));
    expect(files.contents, isEmpty);
  });

  group('an update of the app', () {
    Json published(int stories, {required int version, required DateTime at}) =>
        content.stories(stories)..addAll({'version': version, 'generated_at': at.toUtc().toIso8601String()});
    final monday = DateTime.utc(2027, 3, 1, 12);
    DateTime later(int days) => monday.add(Duration(days: days));

    /// Starts the app [days] after Monday, as it was built with [seed], on the phone that holds [database].
    Future<ProviderContainer> start(int days, {required SeedBundle seed, required AppDatabase database}) async {
      final container = appContainer(content, files: files, seed: seed, open: () => database);
      await withClock(Clock.fixed(later(days)), () => prepare(container));
      return container;
    }

    Future<void> sync(ProviderContainer container, int days) =>
        withClock(Clock.fixed(later(days)), () => container.read(catalogSyncProvider.notifier).again());

    late AppDatabase database;
    setUp(() => database = AppDatabase(NativeDatabase.memory()));

    test('brings its newer stories, without a network, and leaves the progress alone', () async {
      final first = await start(
        1,
        seed: seedFrom(content, published(1, version: 1, at: monday)),
        database: database,
      );
      await first.read(eventLogProvider).append(const StoryOpened('story-1'));
      final newer = seedFrom(content, published(2, version: 2, at: later(2)));
      content.broken = DioExceptionType.connectionError;
      final container = await start(3, seed: newer, database: database);
      expect(await listed(container), hasLength(2));
      expect((await container.read(storyOpenerProvider).open('story-2')).pack.base.storyId, 'story-2');
      expect(await database.select(database.storyProgress).get(), hasLength(1));
    });

    test('takes the files of stories that are no longer published along', () async {
      await start(
        1,
        seed: seedFrom(content, published(2, version: 1, at: monday)),
        database: database,
      );
      final names = files.contents.length;
      await start(
        3,
        seed: seedFrom(content, published(1, version: 2, at: later(2))),
        database: database,
      );
      expect(files.contents, hasLength(names ~/ 2));
    });

    test('does not put older stories in the place of what the server sent', () async {
      final container = await start(
        1,
        seed: seedFrom(content, published(1, version: 1, at: monday)),
        database: database,
      );
      final inside = seedFrom(content, published(2, version: 2, at: later(2)));
      content.publish(published(3, version: 3, at: later(3)));
      await sync(container, 4);
      expect(await listed(await start(5, seed: inside, database: database)), hasLength(3));
    });

    test('leaves what the reader downloaded alone, though the catalog inside the app does not know it', () async {
      final container = await start(
        1,
        seed: seedFrom(content, published(1, version: 1, at: monday)),
        database: database,
      );
      final inside = seedFrom(content, published(2, version: 2, at: later(2)));
      content.publish(published(3, version: 3, at: later(3)));
      await sync(container, 4);
      await container.read(storyOpenerProvider).open('story-3');
      final held = {...files.contents.keys};

      // The new version could not read the catalog of the old one again, and the one inside it knows two stories.
      await database.forgetCatalogs();
      content.broken = DioExceptionType.connectionError;
      final updated = await start(5, seed: inside, database: database);
      expect(await listed(updated), hasLength(2));
      expect(files.contents.keys, containsAll(held));
      expect((await updated.read(storedStoriesProvider).of('story-3')).voices, isNotEmpty);

      // The server says what is published. The story is there again, and nothing of it is fetched anew.
      content
        ..broken = null
        ..asked.clear();
      await sync(updated, 6);
      expect((await updated.read(storyOpenerProvider).open('story-3')).pack.base.storyId, 'story-3');
      expect(content.asked, [catalogPointerPath(course), contains('/catalog/')]);
    });

    test('does not bring back what the publisher has taken back', () async {
      final old = published(1, version: 1, at: monday);
      final inside = seedFrom(content, published(2, version: 2, at: later(2)));
      final container = await start(3, seed: inside, database: database);
      content.publish(old);
      await sync(container, 4);
      expect(await listed(container), hasLength(1));
      expect(await listed(await start(5, seed: inside, database: database)), hasLength(1));
    });

    test('keeps what the phone has when a file inside the app is damaged', () async {
      await start(
        1,
        seed: seedFrom(content, published(1, version: 1, at: monday)),
        database: database,
      );
      final newer = seedFrom(content, published(2, version: 2, at: later(2)));
      final broken = SeedBundle({
        for (final entry in newer.contents.entries) entry.key: entry.key.startsWith('support') ? [1] : entry.value,
      });
      content.broken = DioExceptionType.connectionError;
      final container = await start(3, seed: broken, database: database);
      expect(await listed(container), hasLength(1));
      expect((await container.read(storyOpenerProvider).open('story-1')).pack.base.storyId, 'story-1');
    });
  });

  test('an app without stories inside opens empty', () async {
    final container = appContainer(content, files: files);
    await container.read(seedProvider.future);
    expect(await listed(container), isEmpty);
  });

  test('a damaged file inside the app leaves no catalog behind, and does not keep the app closed', () async {
    final seed = seedFrom(content, content.stories(1));
    final broken = SeedBundle({
      for (final entry in seed.contents.entries) entry.key: entry.key.startsWith('support') ? [1] : entry.value,
    });
    final container = appContainer(content, files: files, seed: broken);
    await prepare(container);
    expect(await container.read(catalogStoreProvider).stateOf(course), isNull);
    await container.read(catalogSyncProvider.future);
    expect(await listed(container), hasLength(1));
  });

  test('a start brings the folder and the list together', () async {
    final container = appContainer(content, files: files, seed: seedFrom(content, content.stories(1)));
    await prepare(container);
    // Left behind by an app that was stopped, and lost with a phone that was restored.
    files.contents['base-1.json.part'] = files.contents.values.first;
    files.contents.removeWhere((name, _) => name.startsWith('audio'));
    final stored = container.read(storedStoriesProvider);
    await stored.reconcile();
    expect(files.contents, hasLength(5));
    expect((await stored.of('story-1')).voices, isEmpty);
    expect((await container.read(storyOpenerProvider).open('story-1')).voice, 'en-us-1');
    expect(files.contents, hasLength(6));
  });
}
