import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/tables.dart';
import 'package:litline/core/progress/progress_event.dart';

/// Going through a story once, on one day or on several.
@immutable
class StoryRound {
  const StoryRound({required this.time, required this.words});

  /// How long it was really read.
  final Duration time;

  /// The words that were looked up, one entry for each touch. Names of people and places are not among them.
  final List<MetWord> words;
}

/// Works out from the events what the reader did in a round.
class StoryRounds {
  StoryRounds(this._database);

  final AppDatabase _database;

  /// The round that began when the story was finished last, or opened for the first time.
  Future<StoryRound> current(String storyId) async {
    final events = _database.events;
    final completed = _database.select(events)
      ..where((event) => event.storyId.equals(storyId) & event.type.equalsValue(EventType.storyCompleted))
      ..orderBy([(event) => OrderingTerm(expression: event.id, mode: OrderingMode.desc)])
      ..limit(1);
    final since = (await completed.getSingleOrNull())?.id ?? 0;
    final round = _database.select(events)
      ..where((event) => event.storyId.equals(storyId) & event.id.isBiggerThanValue(since))
      ..orderBy([(event) => OrderingTerm(expression: event.id)]);
    var time = Duration.zero;
    final words = <MetWord>[];
    for (final row in await round.get()) {
      switch (ProgressEvent.read(row.type, storyId: row.storyId, payload: row.payload)) {
        case ActiveTime(:final seconds, screen: ActiveScreen.reader):
          time += Duration(seconds: seconds);
        case WordTapped(:final word?):
          words.add(word);
        default:
      }
    }
    return StoryRound(time: time, words: words);
  }

  /// The dictionary words that were ever looked up in a story.
  Future<Set<String>> lookedUp(String storyId) async {
    final touches = _database.select(_database.events)
      ..where((event) => event.storyId.equals(storyId) & event.type.equalsValue(EventType.wordTapped));
    return {
      for (final row in await touches.get())
        if (ProgressEvent.read(row.type, storyId: row.storyId, payload: row.payload) case WordTapped(:final word?))
          word.lexeme,
    };
  }
}

final storyRoundsProvider = Provider<StoryRounds>((ref) => StoryRounds(ref.watch(databaseProvider)));
