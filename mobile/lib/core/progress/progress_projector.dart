import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/tables.dart';
import 'package:litline/core/progress/local_day.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/progress/review_scheduler.dart';

/// Works out from the events how far the reader is with stories, words and days. One event at a time while they
/// happen, or all of them again: both give the same tables.
class ProgressProjector {
  const ProgressProjector(this._database, [this._scheduler = const BoxScheduler()]);

  final AppDatabase _database;
  final ReviewScheduler _scheduler;

  Future<void> rebuild() => _database.transaction(() async {
    for (final table in <TableInfo<Table, Object?>>[
      _database.storyProgress,
      _database.lexemeState,
      _database.dailyActivity,
    ]) {
      await _database.delete(table).go();
    }
    final events = _database.select(_database.events)..orderBy([(event) => OrderingTerm(expression: event.id)]);
    for (final row in await events.get()) {
      await apply(row);
    }
  });

  Future<void> apply(EventRow row) async {
    final event = ProgressEvent.read(row.type, storyId: row.storyId, payload: row.payload);
    final at = row.occurredAt;
    switch (event) {
      case StoryOpened(:final storyId):
        await _story(storyId!, (story) => story.copyWith(openedAt: Value(at)));
      case SentenceFinished(:final storyId, :final sentence):
        // Whoever reads a finished story again does not begin it anew.
        await _story(
          storyId!,
          (story) => story.state == StoryState.completed ? story : story.copyWith(lastSentence: Value(sentence)),
        );
      case StoryCompleted(:final storyId, :final mode):
        await _story(
          storyId!,
          (story) => story.copyWith(
            state: StoryState.completed,
            lastSentence: const Value(null),
            completedCount: story.completedCount + 1,
            completedAt: Value(at),
          ),
        );
        // The second round without translations belongs to the same story.
        if (mode == ReadingMode.listen) {
          await _day(row.localDay, (day) => day.copyWith(storiesCompleted: day.storiesCompleted + 1));
        }
      case QuizCompleted(:final storyId, :final correct, :final total):
        if (total == 0) return;
        await _story(
          storyId!,
          (story) => story.copyWith(bestQuizRatio: Value(math.max(story.bestQuizRatio ?? 0, correct / total))),
        );
      case WordTapped(:final storyId, :final word?):
        await _word(row, word, storyId!, (known, today) => (_scheduler.lookUp(known, today), taps: 1, mistakes: 0));
      case QuizAnswered(:final storyId, :final word?, correct: false):
        await _word(
          row,
          word,
          storyId!,
          (known, today) => (_scheduler.answer(known, correct: false, today: today), taps: 0, mistakes: 1),
        );
      case QuizAnswered(:final word?, correct: true):
        final known = await _known(row.course, word.lexeme);
        // Ahead of its day a right answer says nothing new.
        if (known != null && known.word.isDue(row.localDay)) {
          await _save(known, _scheduler.answer(known.word, correct: true, today: row.localDay));
        }
      case ReviewAnswered(:final lexeme, :final correct):
        final known = await _known(row.course, lexeme);
        if (known != null) {
          final next = _scheduler.answer(known.word, correct: correct, today: row.localDay);
          await _save(known, next, mistakes: correct ? 0 : 1);
        }
        await _day(row.localDay, (day) => day.copyWith(reviewsDone: day.reviewsDone + 1));
      case ActiveTime(:final seconds):
        await _day(row.localDay, (day) => day.copyWith(activeSeconds: day.activeSeconds + seconds));
      // The current level and goal are read from the events themselves; the others are kept for what comes later.
      case OnboardingCompleted() ||
          LevelChanged() ||
          LevelKept() ||
          DailyGoalChanged() ||
          TranslationRevealed() ||
          WordTapped(word: null) ||
          QuizAnswered(word: null):
    }
  }

  Future<void> _story(String id, StoryProgressRow Function(StoryProgressRow story) change) async {
    final table = _database.storyProgress;
    final known = await (_database.select(table)..where((row) => row.storyId.equals(id))).getSingleOrNull();
    final story = known ?? StoryProgressRow(storyId: id, state: StoryState.inProgress, completedCount: 0);
    // With its nulls: a row given as it is would leave the old value where the new one is null.
    await _database.into(table).insertOnConflictUpdate(change(story).toCompanion(false));
  }

  Future<void> _day(LocalDay day, DailyActivityRow Function(DailyActivityRow day) change) async {
    final table = _database.dailyActivity;
    final known = await (_database.select(table)..where((row) => row.localDay.equalsValue(day))).getSingleOrNull();
    final row = known ?? DailyActivityRow(localDay: day, activeSeconds: 0, storiesCompleted: 0, reviewsDone: 0);
    await _database.into(table).insertOnConflictUpdate(change(row));
  }

  /// A word that is not in the review yet comes into it.
  Future<void> _word(
    EventRow row,
    MetWord word,
    String storyId,
    (WordState, {int taps, int mistakes}) Function(WordState known, LocalDay today) change,
  ) async {
    final today = row.localDay;
    final known = await _known(row.course, word.lexeme);
    final (next, :taps, :mistakes) = change(known?.word ?? _scheduler.enter(today), today);
    if (known != null) return _save(known, next, taps: taps, mistakes: mistakes);
    await _database
        .into(_database.lexemeState)
        .insert(
          LexemeStateRow(
            course: row.course,
            lexeme: word.lexeme,
            box: next.box,
            dueDay: next.dueDay,
            lastAskedDay: next.lastAskedDay,
            tapCount: taps,
            wrongCount: mistakes,
            storyId: storyId,
            sentenceIndex: word.sentence,
            tokenIndex: word.token,
            sentenceText: word.sentenceText,
            tokenStart: word.tokenStart,
            tokenEnd: word.tokenEnd,
            contextGloss: word.contextGloss,
            lexemeGloss: word.lexemeGloss,
            firstSeenAt: row.occurredAt,
          ),
        );
  }

  Future<LexemeStateRow?> _known(String course, String lexeme) => (_database.select(
    _database.lexemeState,
  )..where((row) => row.course.equals(course) & row.lexeme.equals(lexeme))).getSingleOrNull();

  Future<void> _save(LexemeStateRow known, WordState next, {int taps = 0, int mistakes = 0}) => _database
      .update(_database.lexemeState)
      .replace(
        known.copyWith(
          box: next.box,
          dueDay: Value(next.dueDay),
          lastAskedDay: Value(next.lastAskedDay),
          tapCount: known.tapCount + taps,
          wrongCount: known.wrongCount + mistakes,
        ),
      );
}

extension on LexemeStateRow {
  WordState get word => WordState(box: box, dueDay: dueDay, lastAskedDay: lastAskedDay);
}
