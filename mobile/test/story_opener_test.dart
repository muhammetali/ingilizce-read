import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show ApplyInterceptor, QueryExecutor, QueryInterceptor;
import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/content/catalog_sync.dart';
import 'package:litline/core/content/stored_stories.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/network/failures.dart';

import 'support/app.dart';
import 'support/fake_content.dart';
import 'support/phone.dart';

void main() {
  late FakeContent content;
  late MemoryFiles files;
  late ProviderContainer container;
  late StoryOpener opener;

  setUp(() async {
    content = FakeContent();
    files = MemoryFiles();
    container = appContainer(content, files: files);
    opener = container.read(storyOpenerProvider);
  });

  Future<void> publish(Json catalog) async {
    content.publish(catalog);
    await container.read(catalogSyncProvider.notifier).again();
    content.asked.clear();
  }

  test('fetches a story that is not there and opens it with the standard voice', () async {
    await publish(content.stories(1));
    final opened = await opener.open('story-1');
    expect((opened.voice, opened.shortfall), ('en-us-1', null));
    expect(opened.story.title, 'The Wrong Bus');
    expect(utf8.decode(files.contents[opened.audio.path]!), 'en-us-1 reads story-1');
    expect(utf8.decode(files.contents[opened.words.path]!), 'en-us-1 says the words of story-1');
  });

  test('opens a story that is there without the server', () async {
    await publish(content.stories(1));
    await opener.open('story-1');
    content
      ..asked.clear()
      ..broken = DioExceptionType.connectionError;
    await opener.open('story-1');
    expect(content.asked, isEmpty);
  });

  test('opens with the voice that the reader wants', () async {
    await publish(content.stories(1));
    final opened = await opener.open('story-1', wantedVoice: 'en-us-2');
    expect((opened.voice, opened.pack.timings.voice), ('en-us-2', 'en-us-2'));
  });

  test('a voice that the course no longer has is read by the standard one', () async {
    await publish(content.stories(1));
    expect((await opener.open('story-1', wantedVoice: 'gone')).voice, 'en-us-1');
  });

  test('without a network the voice that is there reads, and says that it is not the wanted one', () async {
    await publish(content.stories(1));
    await opener.open('story-1');
    content.broken = DioExceptionType.connectionError;
    final opened = await opener.open('story-1', wantedVoice: 'en-us-2');
    expect(opened.voice, 'en-us-1');
    expect(opened.shortfall, isA<OfflineFailure>());
  });

  test('without a network a corrected story opens as it was', () async {
    await publish(content.stories(1));
    await opener.open('story-1');
    await publish(content.stories(1, title: 'The Right Bus'));
    content.broken = DioExceptionType.connectionError;
    expect((await opener.open('story-1')).story.title, 'The Wrong Bus');
    content.broken = null;
    expect((await opener.open('story-1')).story.title, 'The Right Bus');
  });

  test('a story that is neither there nor to be had says why', () async {
    await publish(content.stories(1));
    content.broken = DioExceptionType.connectionError;
    await expectLater(opener.open('story-1'), throwsA(isA<OfflineFailure>()));
    await expectLater(opener.open('unknown'), throwsA(isA<IntegrityFailure>()));
  });

  test('a file that is gone from the phone is fetched again', () async {
    await publish(content.stories(1));
    await opener.open('story-1');
    files.contents.removeWhere((name, _) => name.startsWith('support'));
    expect((await opener.open('story-1')).story.title, 'The Wrong Bus');
  });

  test('a damaged file costs the phone nothing else when it cannot be fetched again', () async {
    await publish(content.stories(1));
    await opener.open('story-1');
    await opener.open('story-1', wantedVoice: 'en-us-2');
    files.contents.removeWhere((name, _) => name.startsWith('timings-en-us-1'));
    content.broken = DioExceptionType.connectionError;
    await expectLater(opener.open('story-1'), throwsA(isA<OfflineFailure>()));
    expect((await opener.open('story-1', wantedVoice: 'en-us-2')).voice, 'en-us-2');
  });

  test('a story that does not hold together says so, as everything else that cannot be read', () async {
    final words = contractSample('words');
    // A word whose sound is a recording that is not there.
    ((words['sentences']! as List<Object?>).first! as List<Object?>)[0] = 99;
    await publish(content.stories(1, layers: {'words': words}));
    await expectLater(opener.open('story-1'), throwsA(isA<IntegrityFailure>()));
    await expectLater(opener.openAnew('story-1'), throwsA(isA<IntegrityFailure>()));
    expect(await opener.openStored('story-1'), isNull);
  });

  test('a story that leaves the phone while it is opened is fetched again', () async {
    final leaving = _Leaving();
    final container = appContainer(
      content,
      files: files,
      open: () => AppDatabase(NativeDatabase.memory().interceptWith(leaving)),
    );
    content.publish(content.stories(1));
    await container.read(catalogSyncProvider.notifier).again();
    final opener = container.read(storyOpenerProvider);
    await opener.open('story-1');
    content.asked.clear();
    // It is seen to be there, and is gone when it is read.
    leaving.after = 1;
    expect((await opener.open('story-1')).story.title, 'The Wrong Bus');
    expect(content.asked, hasLength(6));
  });

  test('a story can be fetched anew, whatever is there', () async {
    await publish(content.stories(1));
    final before = await opener.open('story-1');
    files.contents[before.audio.path] = utf8.encode('nothing that can be played');
    content.asked.clear();
    final opened = await opener.openAnew('story-1');
    expect(utf8.decode(files.contents[opened.audio.path]!), 'en-us-1 reads story-1');
    expect(content.asked, hasLength(6));
  });

  test('without a network a story that was to be fetched anew stays as it is', () async {
    await publish(content.stories(1));
    await opener.open('story-1');
    content.broken = DioExceptionType.connectionError;
    await expectLater(opener.openAnew('story-1'), throwsA(isA<OfflineFailure>()));
    expect((await opener.open('story-1')).voice, 'en-us-1');
  });

  test('layers that were not made for each other are refused', () async {
    final catalog = content.stories(1);
    final support = ((storyOf(catalog)['files']! as Json)['support']! as Json);
    final other = FakeContent();
    final stranger = ((storyOf(other.stories(1, title: 'Another Story'))['files']! as Json)['support']! as Json);
    support.addAll(stranger);
    content.files.addAll(other.files);
    await publish(catalog);
    await expectLater(opener.open('story-1'), throwsA(isA<IntegrityFailure>()));
  });

  test('a story that leaves the catalog leaves the phone', () async {
    await publish(content.stories(2));
    await opener.open('story-1');
    await opener.open('story-2');
    await publish(content.stories(1));
    expect(files.contents, hasLength(6));
    expect((await container.read(storedStoriesProvider).of('story-1')).voices, ['en-us-1']);
    expect((await container.read(storedStoriesProvider).of('story-2')).voices, isEmpty);
  });

  test('a corrected catalog does not throw away what can still be read', () async {
    await publish(content.stories(1));
    await opener.open('story-1');
    await publish(content.stories(1, title: 'The Right Bus'));
    expect(files.contents, hasLength(6));
  });
}

/// Answers once that no file is on the phone: to the question about them that comes after [after] others.
class _Leaving extends QueryInterceptor {
  int? after;

  @override
  Future<List<Map<String, Object?>>> runSelect(QueryExecutor executor, String statement, List<Object?> args) async {
    if (after case final left? when statement.contains('FROM "downloads"')) {
      after = left == 0 ? null : left - 1;
      if (left == 0) return const [];
    }
    return super.runSelect(executor, statement, args);
  }
}
