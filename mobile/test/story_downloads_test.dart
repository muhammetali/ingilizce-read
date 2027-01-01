import 'dart:async';
import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/content/stored_stories.dart';
import 'package:litline/core/content/story_downloads.dart';
import 'package:litline/core/network/failures.dart';

import 'support/app.dart';
import 'support/fake_content.dart';
import 'support/phone.dart';

const voice = 'en-us-1';
const otherVoice = 'en-us-2';

void main() {
  late FakeContent content;
  late MemoryFiles files;
  late ProviderContainer container;
  late StoryDownloads downloads;
  late StoredStories stored;
  late List<CatalogStory> stories;

  List<CatalogStory> publish({String title = 'The Wrong Bus'}) =>
      CatalogManifest.fromJson(content.stories(4, title: title)).stories;

  setUp(() {
    content = FakeContent();
    files = MemoryFiles();
    container = appContainer(content, files: files);
    downloads = container.read(storyDownloadsProvider.notifier);
    stored = container.read(storedStoriesProvider);
    stories = publish();
  });

  Future<void> fetch(CatalogStory story, [String voice = voice]) => downloads.fetch(story.id, story.files, voice);

  test('brings the six files that one voice needs', () async {
    final story = stories.first;
    await fetch(story);
    expect(content.asked, hasLength(6));
    expect(files.contents, hasLength(6));
    final there = await stored.of(story.id);
    expect(there.has(story.files, voice), isTrue);
    expect(there.has(story.files, otherVoice), isFalse);
    expect(there.voices, [voice]);
    expect(there.bytes, files.contents.values.fold(0, (sum, bytes) => sum + bytes.length));
  });

  test('another voice brings only what is its own', () async {
    await fetch(stories.first);
    content.asked.clear();
    await fetch(stories.first, otherVoice);
    expect(content.asked, hasLength(4));
    expect(content.asked, everyElement(contains(otherVoice)));
    expect((await stored.of(stories.first.id)).voices, [voice, otherVoice]);
  });

  test('what is there is not fetched again', () async {
    await fetch(stories.first);
    content.asked.clear();
    await fetch(stories.first);
    expect(content.asked, isEmpty);
  });

  test('two wishes for the same story are one download', () async {
    await Future.wait([fetch(stories.first), fetch(stories.first)]);
    expect(content.asked, hasLength(6));
  });

  test('two voices at the same time bring the text once', () async {
    await Future.wait([fetch(stories.first), fetch(stories.first, otherVoice)]);
    expect(content.asked, hasLength(10));
    expect((await stored.of(stories.first.id)).voices, [voice, otherVoice]);
  });

  test('a corrected story takes the place of the earlier one when all of it is there', () async {
    await fetch(stories.first);
    final corrected = publish(title: 'The Right Bus').first;
    expect((await stored.of(corrected.id)).has(corrected.files, voice), isFalse);

    final path = corrected.files.support.path;
    final support = content.files.remove(path)!;
    await expectLater(fetch(corrected), throwsA(isA<ServerFailure>()));
    expect((await stored.of(corrected.id)).has(stories.first.files, voice), isTrue);

    content.files[path] = support;
    await fetch(corrected);
    expect((await stored.of(corrected.id)).has(corrected.files, voice), isTrue);
    expect(files.contents, hasLength(6));
  });

  test('a damaged file is not taken over, and nothing is noted down', () async {
    content.files[stories.first.files.support.path] = [1, 2, 3];
    await expectLater(fetch(stories.first), throwsA(isA<IntegrityFailure>()));
    expect((await stored.of(stories.first.id)).voices, isEmpty);
    await stored.reconcile();
    expect(files.contents, isEmpty);
  });

  test('a phone without room says so', () async {
    files.full = true;
    await expectLater(fetch(stories.first), throwsA(isA<StorageFailure>()));
  });

  test('a download that was broken off can be started again', () async {
    content.broken = DioExceptionType.connectionError;
    await expectLater(fetch(stories.first), throwsA(isA<OfflineFailure>()));
    content.broken = null;
    await fetch(stories.first);
    expect((await stored.of(stories.first.id)).has(stories.first.files, voice), isTrue);
  });

  test('what had arrived when a download broke off is not fetched a second time', () async {
    final story = stories.first;
    final last = story.files.narrations[voice]!.words.path;
    final held = content.files.remove(last)!;
    await expectLater(fetch(story), throwsA(isA<ServerFailure>()));
    expect(files.contents, hasLength(5), reason: 'checked and in the folder');
    expect((await stored.of(story.id)).voices, isEmpty, reason: 'nothing is noted down before all of it is there');

    content
      ..files[last] = held
      ..asked.clear();
    await fetch(story);
    expect(content.asked, [last]);
    expect((await stored.of(story.id)).has(story.files, voice), isTrue);
    expect(files.contents, hasLength(6));
  });

  test('a file in the folder that is not what was published is fetched again', () async {
    final story = stories.first;
    final last = story.files.narrations[voice]!.words.path;
    final held = content.files.remove(last)!;
    await expectLater(fetch(story), throwsA(isA<ServerFailure>()));
    // Damaged since.
    final name = files.contents.keys.firstWhere((name) => name.startsWith('base'));
    files.contents[name] = Uint8List.fromList([1, 2, 3]);

    content
      ..files[last] = held
      ..asked.clear();
    await fetch(story);
    expect(content.asked, unorderedEquals([story.files.base2.path, last]));
    expect(files.contents[name], content.files[story.files.base2.path]);
    expect((await stored.of(story.id)).has(story.files, voice), isTrue);
  });

  test('a download that fails for want of room gives back the room it took', () async {
    // The files fit; the list of them does not.
    final disk = Disk();
    final container = appContainer(content, files: files, disk: disk);
    final downloads = container.read(storyDownloadsProvider.notifier);
    final stored = container.read(storedStoriesProvider);
    final story = stories.first;
    await downloads.fetch(story.id, story.files, otherVoice);
    final held = {...files.contents.keys};
    disk.full = true;
    await expectLater(downloads.fetch(story.id, story.files, voice), throwsA(isA<StorageFailure>()));
    expect(files.contents.keys.toSet(), held, reason: 'what was noted down stays, the rest is gone');
    expect((await stored.of(story.id)).voices, [otherVoice]);
  });

  test('can be called off, while it runs and while it waits', () async {
    content.hold = Completer<void>().future;
    final results = [for (final story in stories) expectLater(fetch(story), throwsA(isA<CancelledFailure>()))];
    await pumpEventQueue();
    expect(container.read(storyDownloadsProvider).keys, [for (final story in stories) story.id]);
    for (final story in stories) {
      downloads.cancel(story.id);
    }
    await Future.wait(results);
    expect(container.read(storyDownloadsProvider), isEmpty);
    expect(files.contents, isEmpty);
  });

  test('two stories at a time, the others wait for their turn', () async {
    final hold = Completer<void>();
    content.hold = hold.future;
    final all = Future.wait(stories.map(fetch));
    await pumpEventQueue();
    expect(content.waiting, 6 * StoryDownloads.atOnce);
    hold.complete();
    await all;
    expect(content.asked, hasLength(6 * stories.length));
  });

  test('says how much is there', () async {
    final seen = <double>[];
    container.listen(storyDownloadsProvider, (_, running) => seen.addAll(running.values));
    await fetch(stories.first);
    expect(seen.first, 0);
    expect(seen.last, 1);
    expect(seen, orderedEquals([...seen]..sort()));
    expect(container.read(storyDownloadsProvider), isEmpty);
  });
}
