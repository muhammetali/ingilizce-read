import 'dart:convert';

import 'package:api_client/api_client.dart';
import 'package:dio/dio.dart';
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

import 'support/app.dart';
import 'support/fake_content.dart';
import 'support/phone.dart';

/// What `make seed` would have put into the app when [catalog] was published.
SeedBundle seedFrom(FakeContent content, Json catalog) {
  content.publish(catalog);
  List<int> published(FileRef file) => content.files[file.path]!;
  final pointer = CatalogPointer.fromJson(jsonDecode(utf8.decode(content.files[catalogPointerPath(course)]!)) as Json);
  final needed = seedOf(CatalogManifest.fromJson(catalog)).values.expand((files) => files);
  return SeedBundle({
    seedPointer: utf8.encode(jsonEncode(pointer.toJson())),
    fileName(pointer.manifest): published(pointer.manifest),
    for (final (kind: _, voice: _, :file) in needed) fileName(file): published(file),
  });
}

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
    expect(await container.read(catalogStoreProvider).manifestOf(course), isNull);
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
