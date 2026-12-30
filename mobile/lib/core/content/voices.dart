import 'package:drift/drift.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/query_provider.dart';

/// The voices that can read the stories, in the order of the catalog.
final voicesProvider = queryProvider<List<VoiceRow>>((ref) {
  final database = ref.watch(databaseProvider);
  final query = database.select(database.voices)
    ..where((voice) => voice.course.equals(ref.watch(envProvider).course))
    ..orderBy([(voice) => OrderingTerm(expression: voice.sortOrder)]);
  return query.watch();
});
