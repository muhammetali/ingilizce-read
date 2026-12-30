import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/content/stored_stories.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/query_provider.dart';
import 'package:litline/core/database/tables.dart';
import 'package:litline/core/progress/reader_profile.dart';
import 'package:litline/core/progress/story_places.dart';

/// What the library shows: one level, and the story to go on with.
@immutable
class Library {
  const Library({required this.units, this.unfinished, this.next});

  /// Of the level of the reader; empty when nothing is published for it.
  final List<LibraryUnit> units;

  /// The story that was opened last and has been read in part, of whichever level.
  final LibraryStory? unfinished;

  /// The first story of the level that has not been read.
  final LibraryStory? next;
}

class LibraryUnit {
  LibraryUnit(this.unit, this.stories);

  final UnitRow unit;
  final List<LibraryStory> stories;

  int get readCount => stories.where((story) => story.isRead).length;
}

@immutable
class LibraryStory {
  const LibraryStory(this.story, this.progress, {required this.isOnPhone});

  final StoryRow story;

  /// Null when it has never been opened.
  final StoryProgressRow? progress;

  /// Whether it can be read without a connection.
  final bool isOnPhone;

  bool get isRead => progress?.state == StoryState.completed;

  /// How many sentences have been read of a story that is not finished.
  int get sentencesRead => progress?.sentencesRead ?? 0;
}

typedef _Row = ({UnitRow unit, StoryRow story, StoryProgressRow? progress});

/// All stories of the course in its order; null while this phone has no catalog.
final _courseProvider = queryProvider<List<_Row>?>((ref) {
  final database = ref.watch(databaseProvider);
  final AppDatabase(:catalogState, :levels, :units, :stories, :storyProgress) = database;
  final query =
      database.select(catalogState).join([
          leftOuterJoin(units, units.course.equalsExp(catalogState.course)),
          leftOuterJoin(levels, levels.course.equalsExp(units.course) & levels.code.equalsExp(units.levelCode)),
          leftOuterJoin(stories, stories.unitId.equalsExp(units.id)),
          leftOuterJoin(storyProgress, storyProgress.storyId.equalsExp(stories.id)),
        ])
        ..where(catalogState.course.equals(ref.watch(envProvider).course))
        ..orderBy([
          for (final order in [levels.sortOrder, units.sortOrder, stories.sortOrder]) OrderingTerm(expression: order),
        ]);
  return query.watch().map(
    (rows) => rows.isEmpty
        ? null
        : [
            for (final row in rows)
              if ((row.readTableOrNull(units), row.readTableOrNull(stories)) case (final unit?, final story?))
                (unit: unit, story: story, progress: row.readTableOrNull(storyProgress)),
          ],
  );
});

/// Null while this phone has no catalog.
final libraryProvider = Provider<AsyncValue<Library?>>((ref) {
  final level = ref.watch(readerProfileProvider.select((profile) => profile.level));
  return switch ((ref.watch(_courseProvider), ref.watch(storiesOnPhoneProvider))) {
    (AsyncError(:final error, :final stackTrace), _) ||
    (_, AsyncError(:final error, :final stackTrace)) => AsyncError(error, stackTrace),
    (AsyncData(value: final rows), AsyncData(value: final onPhone)) => AsyncData(
      rows == null ? null : _libraryOf(rows, onPhone, level ?? rows.firstOrNull?.unit.levelCode),
    ),
    _ => const AsyncLoading(),
  };
});

Library _libraryOf(List<_Row> rows, Map<String, StoredStory> onPhone, String? level) {
  final units = <String, LibraryUnit>{};
  LibraryStory? unfinished;
  LibraryStory? next;
  for (final (:unit, :story, :progress) in rows) {
    final entry = LibraryStory(story, progress, isOnPhone: onPhone[story.id]?.voices.isNotEmpty ?? false);
    if (entry.sentencesRead > 0 && (unfinished == null || entry._openedAt.isAfter(unfinished._openedAt))) {
      unfinished = entry;
    }
    if (unit.levelCode != level) continue;
    units.putIfAbsent(unit.id, () => LibraryUnit(unit, [])).stories.add(entry);
    if (!entry.isRead) next ??= entry;
  }
  return Library(units: units.values.toList(), unfinished: unfinished, next: next);
}

extension on LibraryStory {
  DateTime get _openedAt => progress?.openedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
}
