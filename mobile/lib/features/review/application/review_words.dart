import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/config/remote_config.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/query_provider.dart';
import 'package:litline/core/progress/local_day.dart';
import 'package:litline/core/progress/review_scheduler.dart';
import 'package:litline/core/progress/today.dart';

/// Every word of the reader.
final reviewWordsProvider = queryProvider<List<LexemeStateRow>>((ref) {
  final database = ref.watch(databaseProvider);
  return (database.select(
    database.lexemeState,
  )..where((word) => word.course.equals(ref.watch(envProvider).course))).watch();
});

/// Those of [words] that are asked on [day], [atMost] so many: first the ones that have waited longest.
List<LexemeStateRow> wordsToAsk(Iterable<LexemeStateRow> words, LocalDay day, {required int atMost}) {
  final due =
      [
        for (final word in words)
          if (word.dueDay case final dueDay? when !dueDay.isAfter(day)) (word, dueDay),
      ]..sort((a, b) {
        final byDay = a.$2.compareTo(b.$2);
        if (byDay != 0) return byDay;
        final byAge = a.$1.firstSeenAt.compareTo(b.$1.firstSeenAt);
        return byAge != 0 ? byAge : a.$1.lexeme.compareTo(b.$1.lexeme);
      });
  return [for (final (word, _) in due.take(math.max(0, atMost))) word];
}

/// The words of the reader, and those that are asked now.
@immutable
class Review {
  const Review({required this.words, required this.today, required this.tomorrow});

  final List<LexemeStateRow> words;

  /// What is left of today, in the order it is asked.
  final List<LexemeStateRow> today;

  /// How many words tomorrow begins with.
  final int tomorrow;

  /// How many words are in each group.
  Map<WordGroup, int> get groups {
    final counts = {for (final group in WordGroup.values) group: 0};
    for (final word in words) {
      counts.update(WordGroup.ofBox(word.box), (count) => count + 1);
    }
    return counts;
  }
}

final reviewProvider = Provider<AsyncValue<Review>>((ref) {
  final limit = ref.watch(remoteConfigProvider.select((config) => config.reviewDailyLimit));
  return switch ((ref.watch(reviewWordsProvider), ref.watch(todayProvider))) {
    (AsyncError(:final error, :final stackTrace), _) ||
    (_, AsyncError(:final error, :final stackTrace)) => AsyncError(error, stackTrace),
    (AsyncData(value: final words), AsyncData(value: final today)) => AsyncData(
      Review(
        words: words,
        today: wordsToAsk(words, today.localDay, atMost: limit - today.reviewsDone),
        tomorrow: wordsToAsk(words, today.localDay.plus(1), atMost: limit).length,
      ),
    ),
    _ => const AsyncLoading(),
  };
});
