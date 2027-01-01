import 'dart:async';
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

  /// How many events are read at once when all of them are gone through again.
  static const _atOnce = 1000;

  /// Throws the three tables away and works them out from all events. The events are gone through in memory, and
  /// the database is asked once for a thousand of them and not for every one: a reader of some months has tens of
  /// thousands, and this runs before the app can be used.
  Future<void> rebuild() => _database.transaction(() async {
    final AppDatabase(:events, :storyProgress, :lexemeState, :dailyActivity) = _database;
    for (final table in <TableInfo<Table, Object?>>[storyProgress, lexemeState, dailyActivity]) {
      await _database.delete(table).go();
    }
    final memory = _InMemory();
    for (var last = 0, more = true; more;) {
      final query = _database.select(events)
        ..where((event) => event.id.isBiggerThanValue(last))
        ..orderBy([(event) => OrderingTerm(expression: event.id)])
        ..limit(_atOnce);
      final rows = await query.get();
      for (final row in rows) {
        await _apply(row, memory);
      }
      more = rows.length == _atOnce;
      if (more) last = rows.last.id;
    }
    await _database.batch((batch) {
      // With their nulls, as they are written one at a time.
      batch
        ..insertAll(storyProgress, [for (final story in memory.stories.values) story.toCompanion(false)])
        ..insertAll(lexemeState, [for (final word in memory.words.values) word.toCompanion(false)])
        ..insertAll(dailyActivity, [for (final day in memory.days.values) day.toCompanion(false)]);
    });
  });

  /// Takes one event into the tables, in the transaction that writes the event.
  Future<void> apply(EventRow row) => _apply(row, _InDatabase(_database));

  Future<void> _apply(EventRow row, _Rows rows) async {
    final event = ProgressEvent.read(row.type, storyId: row.storyId, payload: row.payload);
    final at = row.occurredAt;
    switch (event) {
      case StoryOpened(:final storyId):
        await _story(rows, storyId!, (story) => story.copyWith(openedAt: Value(at)));
      case SentenceFinished(:final storyId, :final sentence):
        // Whoever reads a finished story again does not begin it anew.
        await _story(
          rows,
          storyId!,
          (story) => story.state == StoryState.completed ? story : story.copyWith(lastSentence: Value(sentence)),
        );
      case StoryCompleted(:final storyId, :final finishesStory):
        await _story(
          rows,
          storyId!,
          (story) => story.copyWith(
            state: StoryState.completed,
            lastSentence: const Value(null),
            completedCount: story.completedCount + 1,
            completedAt: Value(at),
          ),
        );
        if (finishesStory) {
          await _day(rows, row.localDay, (day) => day.copyWith(storiesCompleted: day.storiesCompleted + 1));
        }
      case QuizCompleted(:final storyId, :final correct, :final total):
        if (total == 0) return;
        await _story(
          rows,
          storyId!,
          (story) => story.copyWith(bestQuizRatio: Value(math.max(story.bestQuizRatio ?? 0, correct / total))),
        );
      case WordTapped(:final storyId, :final word?):
        await _word(
          rows,
          row,
          word,
          storyId!,
          (known, today) => (_scheduler.lookUp(known, today), taps: 1, mistakes: 0),
        );
      case QuizAnswered(:final storyId, :final word?, correct: false):
        await _word(
          rows,
          row,
          word,
          storyId!,
          (known, today) => (_scheduler.answer(known, correct: false, today: today), taps: 0, mistakes: 1),
        );
      case QuizAnswered(:final word?, correct: true):
        final known = await rows.word(row.course, word.lexeme);
        // Ahead of its day a right answer says nothing new.
        if (known != null && known.word.isDue(row.localDay)) {
          await rows.saveWord(_moved(known, _scheduler.answer(known.word, correct: true, today: row.localDay)));
        }
      case ReviewAnswered(:final lexeme, :final correct):
        final known = await rows.word(row.course, lexeme);
        if (known != null) {
          final next = _scheduler.answer(known.word, correct: correct, today: row.localDay);
          await rows.saveWord(_moved(known, next, mistakes: correct ? 0 : 1));
        }
        await _day(rows, row.localDay, (day) => day.copyWith(reviewsDone: day.reviewsDone + 1));
      case ActiveTime(:final seconds):
        await _day(rows, row.localDay, (day) => day.copyWith(activeSeconds: day.activeSeconds + seconds));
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

  Future<void> _story(_Rows rows, String id, StoryProgressRow Function(StoryProgressRow story) change) async {
    final known = await rows.story(id);
    await rows.saveStory(
      change(known ?? StoryProgressRow(storyId: id, state: StoryState.inProgress, completedCount: 0)),
    );
  }

  Future<void> _day(_Rows rows, LocalDay day, DailyActivityRow Function(DailyActivityRow day) change) async {
    final known = await rows.day(day);
    await rows.saveDay(
      change(known ?? DailyActivityRow(localDay: day, activeSeconds: 0, storiesCompleted: 0, reviewsDone: 0)),
    );
  }

  /// A word that is not in the review yet comes into it.
  Future<void> _word(
    _Rows rows,
    EventRow row,
    MetWord word,
    String storyId,
    (WordState, {int taps, int mistakes}) Function(WordState known, LocalDay today) change,
  ) async {
    final today = row.localDay;
    final known = await rows.word(row.course, word.lexeme);
    final (next, :taps, :mistakes) = change(known?.word ?? _scheduler.enter(today), today);
    await rows.saveWord(
      known != null
          ? _moved(known, next, taps: taps, mistakes: mistakes)
          : LexemeStateRow(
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

  static LexemeStateRow _moved(LexemeStateRow known, WordState next, {int taps = 0, int mistakes = 0}) =>
      known.copyWith(
        box: next.box,
        dueDay: Value(next.dueDay),
        lastAskedDay: Value(next.lastAskedDay),
        tapCount: known.tapCount + taps,
        wrongCount: known.wrongCount + mistakes,
      );
}

/// The three tables as the projector reads and writes them. A row is written whole, with its nulls: what it had
/// before does not show through.
abstract interface class _Rows {
  FutureOr<StoryProgressRow?> story(String id);
  FutureOr<void> saveStory(StoryProgressRow story);

  FutureOr<DailyActivityRow?> day(LocalDay day);
  FutureOr<void> saveDay(DailyActivityRow day);

  FutureOr<LexemeStateRow?> word(String course, String lexeme);
  FutureOr<void> saveWord(LexemeStateRow word);
}

/// In the database, where every event that happens is taken at once.
class _InDatabase implements _Rows {
  _InDatabase(this._database);

  final AppDatabase _database;

  @override
  Future<StoryProgressRow?> story(String id) =>
      (_database.select(_database.storyProgress)..where((row) => row.storyId.equals(id))).getSingleOrNull();

  @override
  Future<void> saveStory(StoryProgressRow story) =>
      _database.into(_database.storyProgress).insertOnConflictUpdate(story.toCompanion(false));

  @override
  Future<DailyActivityRow?> day(LocalDay day) =>
      (_database.select(_database.dailyActivity)..where((row) => row.localDay.equalsValue(day))).getSingleOrNull();

  @override
  Future<void> saveDay(DailyActivityRow day) =>
      _database.into(_database.dailyActivity).insertOnConflictUpdate(day.toCompanion(false));

  @override
  Future<LexemeStateRow?> word(String course, String lexeme) => (_database.select(
    _database.lexemeState,
  )..where((row) => row.course.equals(course) & row.lexeme.equals(lexeme))).getSingleOrNull();

  @override
  Future<void> saveWord(LexemeStateRow word) =>
      _database.into(_database.lexemeState).insertOnConflictUpdate(word.toCompanion(false));
}

/// In memory, while all events are gone through again. Kept in the order in which the rows came to be.
class _InMemory implements _Rows {
  final stories = <String, StoryProgressRow>{};
  final days = <LocalDay, DailyActivityRow>{};
  final words = <(String, String), LexemeStateRow>{};

  @override
  StoryProgressRow? story(String id) => stories[id];

  @override
  void saveStory(StoryProgressRow story) => stories[story.storyId] = story;

  @override
  DailyActivityRow? day(LocalDay day) => days[day];

  @override
  void saveDay(DailyActivityRow day) => days[day.localDay] = day;

  @override
  LexemeStateRow? word(String course, String lexeme) => words[(course, lexeme)];

  @override
  void saveWord(LexemeStateRow word) => words[(word.course, word.lexeme)] = word;
}

extension on LexemeStateRow {
  WordState get word => WordState(box: box, dueDay: dueDay, lastAskedDay: lastAskedDay);
}
