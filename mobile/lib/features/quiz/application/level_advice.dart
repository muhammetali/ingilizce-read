import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/tables.dart';
import 'package:litline/core/progress/progress_event.dart';

/// How a story went when it was read for the first time.
@immutable
class FirstReading {
  const FirstReading({required this.lookedUp, this.quiz});

  /// The share of its words that were looked up.
  final double lookedUp;

  /// The share of right answers in its first quiz; null when there was none.
  final double? quiz;
}

enum LevelFit { tooEasy, right, tooHard }

/// Whether the stories of a level suit a reader, going by the last ones.
LevelFit fitOf(List<FirstReading> last) {
  if (last.length < _enoughStories) return LevelFit.right;
  final lookedUp = _average([for (final story in last) story.lookedUp])!;
  final quiz = _average([for (final story in last) ?story.quiz]);
  if (lookedUp > _manyLookedUp || (quiz != null && quiz < _weakQuiz)) return LevelFit.tooHard;
  if (lookedUp < _fewLookedUp && (quiz == null || quiz >= _strongQuiz)) return LevelFit.tooEasy;
  return LevelFit.right;
}

const _enoughStories = 3;
const _fewLookedUp = 0.02;
const _manyLookedUp = 0.15;
const _strongQuiz = 0.8;
const _weakQuiz = 0.5;

/// So many stories are finished before the same advice is given to someone who did not want it.
const _storiesOfPeace = 5;

double? _average(List<double> values) => values.isEmpty ? null : values.reduce((a, b) => a + b) / values.length;

/// Another level that may suit the reader better.
@immutable
class LevelAdvice {
  const LevelAdvice({required this.from, required this.to, required this.isHarder});

  /// Codes of levels.
  final String from;
  final String to;
  final bool isHarder;
}

/// Works out from the events which level to recommend.
class LevelAdviser {
  LevelAdviser(this._database, {required this._course});

  final AppDatabase _database;
  final String _course;

  /// Null when the level suits the reader, or when there is no other in that direction.
  Future<LevelAdvice?> advice() async {
    final story = {
      for (final row in await (_database.select(_database.stories)..where((row) => row.course.equals(_course))).get())
        row.id: row,
    };
    final record = _Record(await _events());
    final level = record.level;
    if (level == null) return null;
    final finished = [
      for (final id in record.finished)
        if (story[id] case final row? when row.levelCode == level) record.readingOf(row),
    ];
    final fit = fitOf(finished.reversed.take(_enoughStories).toList());
    if (fit == LevelFit.right) return null;

    final isHarder = fit == LevelFit.tooEasy;
    final to = await _besides(level, {for (final row in story.values) row.levelCode}, harder: isHarder);
    if (to == null || (record.finishedSinceRefusal[to] ?? _storiesOfPeace) < _storiesOfPeace) return null;
    return LevelAdvice(from: level, to: to, isHarder: isHarder);
  }

  Future<List<ProgressEvent>> _events() async {
    final events = _database.select(_database.events)
      ..where(
        (event) =>
            event.course.equals(_course) &
            event.type.isInValues([
              EventType.onboardingCompleted,
              EventType.levelChanged,
              EventType.levelKept,
              EventType.wordTapped,
              EventType.storyCompleted,
              EventType.quizCompleted,
            ]),
      )
      ..orderBy([(event) => OrderingTerm(expression: event.id)]);
    return [
      for (final row in await events.get()) ProgressEvent.read(row.type, storyId: row.storyId, payload: row.payload),
    ];
  }

  /// The nearest level with something to read.
  Future<String?> _besides(String level, Set<String> withStories, {required bool harder}) async {
    final levels = _database.select(_database.levels)
      ..where((row) => row.course.equals(_course))
      ..orderBy([
        (row) => OrderingTerm(expression: row.sortOrder, mode: harder ? OrderingMode.asc : OrderingMode.desc),
      ]);
    final codes = [for (final row in await levels.get()) row.code];
    return codes.skipWhile((code) => code != level).skip(1).where(withStories.contains).firstOrNull;
  }
}

/// What the events say about the level.
class _Record {
  _Record(List<ProgressEvent> events) {
    for (final event in events) {
      switch (event) {
        case OnboardingCompleted(:final level):
          _choose(level);
        case LevelChanged(:final to):
          _choose(to);
        case LevelKept(:final offered):
          finishedSinceRefusal[offered] = 0;
        case WordTapped(:final storyId?, :final word?) when !_done.contains(storyId):
          (_lookedUp[storyId] ??= {}).add(word.lexeme);
        case StoryCompleted(:final storyId?, finishesStory: true) when _done.add(storyId):
          finished.add(storyId);
          finishedSinceRefusal.updateAll((_, count) => count + 1);
        case QuizCompleted(:final storyId?, :final correct, :final total):
          _quiz.putIfAbsent(storyId, () => correct / total);
        default:
      }
    }
  }

  String? level;

  /// The stories that were finished for the first time since the level was chosen. Those from before have been
  /// answered by that choice.
  final finished = <String>[];

  /// By the level that was refused.
  final finishedSinceRefusal = <String, int>{};
  final _done = <String>{};
  final _lookedUp = <String, Set<String>>{};
  final _quiz = <String, double>{};

  void _choose(String chosen) {
    level = chosen;
    finished.clear();
  }

  FirstReading readingOf(StoryRow story) =>
      FirstReading(lookedUp: (_lookedUp[story.id]?.length ?? 0) / story.wordCount, quiz: _quiz[story.id]);
}

final levelAdviserProvider = Provider<LevelAdviser>(
  (ref) => LevelAdviser(ref.watch(databaseProvider), course: ref.watch(envProvider).course),
);
