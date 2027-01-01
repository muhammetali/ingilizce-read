import 'package:api_client/api_client.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/content/content_files.dart';
import 'package:litline/core/content/seed.dart';
import 'package:litline/core/content/story_files.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/query_provider.dart';
import 'package:litline/core/database/tables.dart';

/// The files of one story that are on this phone.
class StoredStory {
  StoredStory(Iterable<DownloadRow> rows) : _rows = {for (final row in rows) (row.kind, row.voice): row};

  final Map<(DownloadKind, String), DownloadRow> _rows;

  /// Whether the published version of [files] can be read with [voice].
  bool has(StoryFiles files, String voice) =>
      files.neededFor(voice).every((needed) => _rows[(needed.kind, needed.voice)]?.sha256 == needed.file.sha256);

  /// The voices that the story can be read with, though perhaps in an earlier version.
  List<String> get voices => [
    if (this[DownloadKind.base] != null && this[DownloadKind.support] != null)
      for (final (kind, voice) in _rows.keys)
        if (kind == DownloadKind.audio && _ofVoice.every((kind) => _rows.containsKey((kind, voice)))) voice,
  ];

  static const _ofVoice = [DownloadKind.audio, DownloadKind.timings, DownloadKind.wordsAudio, DownloadKind.words];

  DownloadRow? operator [](DownloadKind kind) => _rows[(kind, '')];
  DownloadRow? ofVoice(DownloadKind kind, String voice) => _rows[(kind, voice)];

  int get bytes => _rows.values.fold(0, (sum, row) => sum + row.bytes);
}

/// Knows which files of the stories are on this phone, and throws away what nobody needs any more.
class StoredStories {
  StoredStories(this._database, this._files);

  final AppDatabase _database;
  final ContentFiles _files;

  Stream<Map<String, StoredStory>> watch() => _database.select(_database.downloads).watch().map((rows) {
    final stories = <String, List<DownloadRow>>{};
    for (final row in rows) {
      stories.putIfAbsent(row.storyId, () => []).add(row);
    }
    return stories.map((id, rows) => MapEntry(id, StoredStory(rows)));
  });

  Future<StoredStory> of(String storyId) async =>
      StoredStory(await (_database.select(_database.downloads)..where((row) => row.storyId.equals(storyId))).get());

  /// Takes note of files that have been put into the folder. What the story had from earlier versions goes.
  Future<void> add(String storyId, StoryFiles published, List<NeededFile> files) {
    final current = {
      for (final voice in published.narrations.keys)
        for (final needed in published.neededFor(voice)) needed.file.sha256,
    };
    return _change(() async {
      await _database.batch((batch) {
        batch.insertAllOnConflictUpdate(_database.downloads, [
          for (final (:kind, :voice, :file) in files)
            DownloadsCompanion.insert(
              storyId: storyId,
              kind: kind,
              voice: Value(voice),
              sha256: file.sha256,
              name: fileName(file),
              bytes: file.bytes,
            ),
        ]);
      });
      await (_database.delete(
        _database.downloads,
      )..where((row) => row.storyId.equals(storyId) & row.sha256.isNotIn(current))).go();
    });
  }

  Future<void> remove(String storyId) =>
      _change(() => (_database.delete(_database.downloads)..where((row) => row.storyId.equals(storyId))).go());

  /// Lets go of the stories that have left the catalog. What the reader did with them stays.
  Future<void> removeUnpublished() {
    final published = _database.selectOnly(_database.stories)..addColumns([_database.stories.id]);
    return _change(
      () => (_database.delete(_database.downloads)..where((row) => row.storyId.isNotInQuery(published))).go(),
    );
  }

  Future<void> removeAll() => _change(() => _database.delete(_database.downloads).go());

  /// Deletes those of [names] that lie in the folder without a note: files of a download that did not come to its end.
  Future<void> release(Iterable<String> names) async => _files.delete(names.toSet().difference(await _names()));

  /// Brings the list and the folder together: a backup restores the one without the other, and an app that was stopped
  /// leaves files behind. Only before anything is downloaded.
  Future<void> reconcile() async {
    final there = await _files.names();
    final missing = (await _names()).difference(there);
    if (missing.isNotEmpty) {
      await (_database.delete(_database.downloads)..where((row) => row.name.isIn(missing))).go();
    }
    await _files.delete(there.difference(await _names()));
  }

  /// The files go after the list has been changed: one that is left over does no harm, one that is missing does.
  Future<void> _change(Future<void> Function() change) async {
    final before = await _names();
    await _database.transaction(change);
    await _files.delete(before.difference(await _names()));
  }

  Future<Set<String>> _names() async => {for (final row in await _database.select(_database.downloads).get()) row.name};
}

final storedStoriesProvider = Provider<StoredStories>(
  (ref) => StoredStories(ref.watch(databaseProvider), ref.watch(contentFilesProvider)),
);

/// By the id of the story.
final storiesOnPhoneProvider = queryProvider<Map<String, StoredStory>>(
  (ref) => ref.watch(storedStoriesProvider).watch(),
);
