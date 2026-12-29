import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/tables.dart';

class LibraryUnit {
  LibraryUnit(this.unit, this.stories);

  final UnitRow unit;
  final List<LibraryStory> stories;

  int get readCount => stories.where((story) => story.state == StoryState.completed).length;
}

class LibraryStory {
  LibraryStory(this.story, this.state);

  final StoryRow story;
  final StoryState state;
}

/// The units with their stories, from the easiest level on; null while this phone has no catalog.
final libraryProvider = StreamProvider<List<LibraryUnit>?>((ref) {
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
          OrderingTerm(expression: levels.sortOrder),
          OrderingTerm(expression: units.sortOrder),
          OrderingTerm(expression: stories.sortOrder),
        ]);
  return query.watch().map((rows) {
    if (rows.isEmpty) return null;
    final library = <String, LibraryUnit>{};
    for (final row in rows) {
      final unit = row.readTableOrNull(units);
      final story = row.readTableOrNull(stories);
      if (unit == null || story == null) continue;
      final state = row.readTableOrNull(storyProgress)?.state ?? StoryState.notStarted;
      library.putIfAbsent(unit.id, () => LibraryUnit(unit, [])).stories.add(LibraryStory(story, state));
    }
    return library.values.toList();
  });
}, retry: (_, _) => null);
