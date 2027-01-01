import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/query_provider.dart';
import 'package:litline/core/database/tables.dart';
import 'package:litline/core/progress/goal_days.dart';
import 'package:litline/core/progress/reader_profile.dart';
import 'package:litline/core/progress/review_scheduler.dart';

/// How far the reader is.
@immutable
class Progress {
  const Progress({required this.days, required this.level, required this.words});

  final GoalDays days;

  /// Null when nothing is published for the level of the reader.
  final LevelProgress? level;
  final LookedUpWords words;
}

/// A level and how many of its stories are read.
typedef LevelProgress = ({LevelRow level, int read, int all});

/// How many words were ever looked up, and how many of these are learned by now.
typedef LookedUpWords = ({int all, int learned});

final _levelProgressProvider = queryProvider<LevelProgress?>((ref) {
  final database = ref.watch(databaseProvider);
  final AppDatabase(:levels, :stories, :storyProgress) = database;
  final all = stories.id.count();
  final read = storyProgress.storyId.count();
  final query =
      database.select(levels).join([
          innerJoin(stories, stories.course.equalsExp(levels.course) & stories.levelCode.equalsExp(levels.code)),
          leftOuterJoin(
            storyProgress,
            storyProgress.storyId.equalsExp(stories.id) & storyProgress.state.equalsValue(StoryState.completed),
          ),
        ])
        ..addColumns([all, read])
        ..where(
          levels.course.equals(ref.watch(envProvider).course) &
              levels.code.equalsNullable(ref.watch(readerProfileProvider.select((profile) => profile.level))),
        )
        ..groupBy([levels.course, levels.code]);
  return query.watchSingleOrNull().map(
    (row) => row == null ? null : (level: row.readTable(levels), read: row.read(read)!, all: row.read(all)!),
  );
});

final _lookedUpWordsProvider = queryProvider<LookedUpWords>((ref) {
  final database = ref.watch(databaseProvider);
  final table = database.lexemeState;
  final count = table.lexeme.count();
  final query = database.selectOnly(table)
    ..addColumns([table.box, count])
    ..where(table.course.equals(ref.watch(envProvider).course) & table.tapCount.isBiggerThanValue(0))
    ..groupBy([table.box]);
  return query.watch().map((rows) {
    var (all, learned) = (0, 0);
    for (final row in rows) {
      final words = row.read(count)!;
      all += words;
      if (WordGroup.ofBox(row.read(table.box)!) == WordGroup.learned) learned += words;
    }
    return (all: all, learned: learned);
  });
});

final progressProvider = Provider<AsyncValue<Progress>>(
  (ref) => fromBoth(
    ref.watch(goalDaysProvider),
    fromBoth(ref.watch(_levelProgressProvider), ref.watch(_lookedUpWordsProvider), (level, words) => (level, words)),
    (days, rest) => Progress(days: days, level: rest.$1, words: rest.$2),
  ),
);

/// Asks the phone again, after it could not say.
void readProgressAgain(WidgetRef ref) {
  readGoalDaysAgain(ref);
  ref
    ..invalidate(_levelProgressProvider)
    ..invalidate(_lookedUpWordsProvider);
}
