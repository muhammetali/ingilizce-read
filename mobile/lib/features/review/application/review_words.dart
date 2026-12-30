import 'package:litline/core/config/env.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/query_provider.dart';
import 'package:litline/core/progress/review_scheduler.dart';

/// How many words of the reader are in each group. Empty when there is no word yet.
final wordGroupsProvider = queryProvider<Map<WordGroup, int>>((ref) {
  final database = ref.watch(databaseProvider);
  final words = database.select(database.lexemeState)
    ..where((word) => word.course.equals(ref.watch(envProvider).course));
  return words.watch().map((rows) {
    final counts = <WordGroup, int>{};
    for (final row in rows) {
      counts.update(WordGroup.ofBox(row.box), (count) => count + 1, ifAbsent: () => 1);
    }
    return counts;
  });
});
