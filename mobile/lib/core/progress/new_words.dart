import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/progress/local_day.dart';
import 'package:litline/core/progress/progress_event.dart';

/// Says which words have come into the review.
class NewWords {
  NewWords(this._database);

  final AppDatabase _database;

  /// Those that a story brought in today, in the order they were met.
  Future<List<String>> todayFrom(String storyId) async {
    final words = _database.select(_database.lexemeState)
      ..where((word) => word.storyId.equals(storyId))
      ..orderBy([(word) => OrderingTerm(expression: word.firstSeenAt)]);
    final today = LocalDay.of(clock.now());
    return [
      for (final row in await words.get())
        if (LocalDay.of(row.firstSeenAt) == today)
          wordIn(row.sentenceText, start: row.tokenStart, end: row.tokenEnd, lexeme: row.lexeme),
    ];
  }
}

final newWordsProvider = Provider<NewWords>((ref) => NewWords(ref.watch(databaseProvider)));
