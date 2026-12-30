import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/database/database.dart';

/// The levels that have something to read, from the easiest on; null while this phone has no catalog.
final levelsProvider = StreamProvider<List<LevelRow>?>((ref) {
  final database = ref.watch(databaseProvider);
  final AppDatabase(:catalogState, :levels, :stories) = database;
  final withStories = existsQuery(
    database.select(stories)
      ..where((story) => story.course.equalsExp(levels.course) & story.levelCode.equalsExp(levels.code)),
  );
  final query =
      database.select(catalogState).join([
          leftOuterJoin(levels, levels.course.equalsExp(catalogState.course) & withStories),
        ])
        ..where(catalogState.course.equals(ref.watch(envProvider).course))
        ..orderBy([OrderingTerm(expression: levels.sortOrder)]);
  return query.watch().map((rows) => rows.isEmpty ? null : [for (final row in rows) ?row.readTableOrNull(levels)]);
}, retry: (_, _) => null);
