import 'dart:math';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart'
    show ApplyInterceptor, BatchedStatements, OrderingTerm, QueryExecutor, QueryInterceptor, Value;
import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/config/app_version.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/tables.dart';
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/local_day.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/progress/progress_projector.dart';

import 'support/app.dart';
import 'support/fake_content.dart';

MetWord word(String lexeme, {int sentence = 0, int token = 1}) => MetWord(
  lexeme: lexeme,
  sentence: sentence,
  token: token,
  sentenceText: 'Deniz gets on the bus.',
  tokenStart: 6,
  tokenEnd: 10,
  contextGloss: 'biner',
  lexemeGloss: 'almak',
);

WordTapped tapped(String lexeme, {String story = 's'}) => WordTapped(story, sentence: 0, token: 1, word: word(lexeme));

void main() {
  late ProviderContainer container;
  late AppDatabase database;
  late EventLog log;
  setUp(() {
    container = appContainer(FakeContent());
    database = container.read(databaseProvider);
    log = container.read(eventLogProvider);
  });

  /// Writes the events down at noon of the given day of January 2027.
  Future<void> on(int day, List<ProgressEvent> events) => withClock(Clock.fixed(DateTime(2027, 1, day, 12)), () async {
    for (final event in events) {
      await log.append(event);
    }
  });

  Future<StoryProgressRow> story([String id = 's']) =>
      (database.select(database.storyProgress)..where((row) => row.storyId.equals(id))).getSingle();
  Future<LexemeStateRow?> lexeme(String id) =>
      (database.select(database.lexemeState)..where((row) => row.lexeme.equals(id))).getSingleOrNull();
  Future<DailyActivityRow> day(String day) =>
      (database.select(database.dailyActivity)..where((row) => row.localDay.equals(day))).getSingle();

  test('an event knows its course, its day and the version of the app', () async {
    final moment = DateTime(2027, 1, 2, 1, 30);
    await withClock(Clock.fixed(moment), () => log.append(const StoryOpened('s')));
    final event = await database.select(database.events).getSingle();
    expect((event.type, event.course, event.storyId), (EventType.storyOpened, course, 's'));
    expect((event.occurredAt, event.localDay, event.appBuild), (moment.toUtc(), '2027-01-01', 7));
    expect(event.uuid, hasLength(36));
  });

  test('every kind of event comes back as it was written', () async {
    final events = <ProgressEvent>[
      const OnboardingCompleted(level: 'A1', dailyGoalMinutes: 10),
      const LevelChanged(from: 'A1', to: 'A2', reason: LevelChangeReason.suggested),
      const LevelKept(level: 'A1', offered: 'A2'),
      const DailyGoalChanged(minutes: 15),
      const StoryOpened('s'),
      const SentenceFinished('s', sentence: 3, mode: ReadingMode.reread),
      tapped('get|VERB'),
      const WordTapped('s', sentence: 0, token: 0, word: null),
      const TranslationRevealed('s', sentence: 2),
      const StoryCompleted('s', mode: ReadingMode.listen, seconds: 90),
      QuizAnswered('s', kind: QuizItemKind.word, index: 1, correct: false, word: word('bus|NOUN')),
      const QuizAnswered('s', kind: QuizItemKind.question, index: 0, correct: true),
      const QuizCompleted('s', correct: 1, total: 2),
      const ReviewAnswered(lexeme: 'bus|NOUN', correct: true),
      const ActiveTime(seconds: 30, screen: ActiveScreen.quiz),
    ];
    expect(events.map((event) => event.type).toSet(), EventType.values.toSet());
    await on(1, events);
    final rows = await (database.select(database.events)..orderBy([(row) => OrderingTerm(expression: row.id)])).get();
    for (final (index, row) in rows.indexed) {
      final read = ProgressEvent.read(row.type, storyId: row.storyId, payload: row.payload);
      expect(read.runtimeType, events[index].runtimeType);
      expect(read.payload, events[index].payload);
    }
  });

  group('a story', () {
    test('goes on where the last finished sentence was', () async {
      await on(1, [const StoryOpened('s')]);
      expect(((await story()).state, (await story()).lastSentence), (StoryState.inProgress, null));
      await on(1, [
        for (final sentence in [0, 1, 2, 1]) SentenceFinished('s', sentence: sentence, mode: ReadingMode.listen),
      ]);
      expect((await story()).lastSentence, 1);
    });

    test('has nothing to go on with once it is finished', () async {
      await on(1, [
        const StoryOpened('s'),
        const SentenceFinished('s', sentence: 1, mode: ReadingMode.listen),
        const StoryCompleted('s', mode: ReadingMode.listen, seconds: 90),
      ]);
      expect(((await story()).state, (await story()).lastSentence), (StoryState.completed, null));
    });

    test('knows when it was opened last', () async {
      await on(1, [const StoryOpened('s')]);
      await on(3, [const StoryOpened('s')]);
      expect((await story()).openedAt, DateTime(2027, 1, 3, 12).toUtc());
    });

    test('stays finished when it is read again', () async {
      await on(1, [const StoryOpened('s'), const StoryCompleted('s', mode: ReadingMode.listen, seconds: 90)]);
      await on(2, [
        const StoryOpened('s'),
        const SentenceFinished('s', sentence: 0, mode: ReadingMode.listen),
        const StoryCompleted('s', mode: ReadingMode.reread, seconds: 60),
      ]);
      final row = await story();
      expect((row.state, row.lastSentence, row.completedCount), (StoryState.completed, null, 2));
      expect(row.completedAt, DateTime(2027, 1, 2, 12).toUtc());
    });

    test('keeps the best result of its quiz', () async {
      for (final correct in [2, 5, 3]) {
        await on(1, [QuizCompleted('s', correct: correct, total: 6)]);
      }
      expect((await story()).bestQuizRatio, closeTo(5 / 6, 1e-9));
    });
  });

  group('a word', () {
    test('comes into the review with its sentence when it is looked up', () async {
      await on(1, [tapped('get|VERB'), tapped('get|VERB', story: 'other')]);
      final row = (await lexeme('get|VERB'))!;
      expect((row.box, row.dueDay, row.tapCount, row.wrongCount), (1, '2027-01-02', 2, 0));
      expect((row.storyId, row.sentenceIndex, row.tokenIndex), ('s', 0, 1));
      expect(row.sentenceText.substring(row.tokenStart, row.tokenEnd), 'gets');
      expect((row.contextGloss, row.lexemeGloss), ('biner', 'almak'));
    });

    test('a name does not', () async {
      await on(1, [const WordTapped('s', sentence: 0, token: 0, word: null)]);
      expect(await database.select(database.lexemeState).get(), isEmpty);
    });

    test('a wrong answer in the quiz brings it in, or back to the first box', () async {
      QuizAnswered answered({required bool correct}) =>
          QuizAnswered('s', kind: QuizItemKind.word, index: 0, correct: correct, word: word('bus|NOUN'));
      await on(1, [answered(correct: true)]);
      expect(await lexeme('bus|NOUN'), isNull);
      await on(1, [answered(correct: false)]);
      expect((await lexeme('bus|NOUN'))!.wrongCount, 1);
      await on(2, [const ReviewAnswered(lexeme: 'bus|NOUN', correct: true)]);
      expect((await lexeme('bus|NOUN'))!.box, 2);
      // Not due yet: a right answer changes nothing, a wrong one does.
      await on(3, [answered(correct: true)]);
      expect(((await lexeme('bus|NOUN'))!.box, (await lexeme('bus|NOUN'))!.dueDay), (2, '2027-01-04'));
      await on(3, [answered(correct: false)]);
      expect(((await lexeme('bus|NOUN'))!.box, (await lexeme('bus|NOUN'))!.dueDay), (1, '2027-01-04'));
      await on(4, [answered(correct: true)]);
      expect((await lexeme('bus|NOUN'))!.box, 2);
    });

    test('is learned after five right answers and forgotten when it is looked up again', () async {
      await on(1, [tapped('get|VERB')]);
      for (final day in [2, 4, 8, 16, 32]) {
        await on(day, [const ReviewAnswered(lexeme: 'get|VERB', correct: true)]);
      }
      expect(((await lexeme('get|VERB'))!.box, (await lexeme('get|VERB'))!.dueDay), (6, null));
      await on(40, [tapped('get|VERB')]);
      expect(((await lexeme('get|VERB'))!.box, (await lexeme('get|VERB'))!.dueDay), (3, '2027-02-13'));
    });
  });

  test('a day adds up what was done until four in the morning', () async {
    Future<void> at(DateTime moment, ProgressEvent event) => withClock(Clock.fixed(moment), () => log.append(event));
    await at(DateTime(2027, 1, 1, 22), const ActiveTime(seconds: 100, screen: ActiveScreen.reader));
    await at(DateTime(2027, 1, 2, 3, 59), const ActiveTime(seconds: 20, screen: ActiveScreen.quiz));
    await at(DateTime(2027, 1, 2, 4), const ActiveTime(seconds: 3, screen: ActiveScreen.review));
    await at(DateTime(2027, 1, 2, 5), const StoryCompleted('s', mode: ReadingMode.listen, seconds: 9));
    await at(DateTime(2027, 1, 2, 6), const StoryCompleted('s', mode: ReadingMode.reread, seconds: 9));
    await at(DateTime(2027, 1, 2, 7), const ReviewAnswered(lexeme: 'unknown', correct: true));
    expect((await day('2027-01-01')).activeSeconds, 120);
    final second = await day('2027-01-02');
    expect((second.activeSeconds, second.storiesCompleted, second.reviewsDone), (3, 1, 1));
  });

  test('all events played again give the same tables', () async {
    final random = Random(1);
    T one<T>(List<T> values) => values[random.nextInt(values.length)];
    for (var day = 1; day <= 60; day++) {
      await on(day, [
        for (var count = 0; count < 12; count++)
          switch (random.nextInt(8)) {
            0 => StoryOpened(one(['a', 'b', 'c'])),
            1 => SentenceFinished(one(['a', 'b', 'c']), sentence: random.nextInt(9), mode: one(ReadingMode.values)),
            2 => StoryCompleted(one(['a', 'b', 'c']), mode: one(ReadingMode.values), seconds: 60),
            3 => tapped(one(['x', 'y', 'z']), story: one(['a', 'b'])),
            4 => QuizAnswered(
              'a',
              kind: QuizItemKind.word,
              index: 0,
              correct: random.nextBool(),
              word: word(one(['x', 'y'])),
            ),
            5 => QuizCompleted(one(['a', 'b']), correct: random.nextInt(6), total: 6),
            6 => ReviewAnswered(lexeme: one(['x', 'y', 'z']), correct: random.nextInt(4) > 0),
            _ => ActiveTime(seconds: random.nextInt(300), screen: one(ActiveScreen.values)),
          },
      ]);
    }
    Future<List<Set<Object>>> tables() async => [
      {...await database.select(database.storyProgress).get()},
      {...await database.select(database.lexemeState).get()},
      {...await database.select(database.dailyActivity).get()},
    ];
    final before = await tables();
    expect(before.map((rows) => rows.length), [3, 3, 60]);
    await ProgressProjector(database).rebuild();
    expect(await tables(), before);
  });

  test('working everything out again asks the database a few times, not once for every event', () async {
    final asked = _Asked();
    final database = AppDatabase(NativeDatabase.memory().interceptWith(asked));
    addTearDown(database.close);
    const stories = 250;
    final moment = DateTime.utc(2027, 1, 2, 12);
    await database.batch((batch) {
      batch.insertAll(database.events, [
        for (var story = 0; story < stories; story++)
          for (final (index, event) in <ProgressEvent>[
            StoryOpened('story-$story'),
            for (var sentence = 0; sentence < 6; sentence++)
              SentenceFinished('story-$story', sentence: sentence, mode: ReadingMode.listen),
            tapped('word-${story % 40}|NOUN', story: 'story-$story'),
            StoryCompleted('story-$story', mode: ReadingMode.listen, seconds: 60),
            ReviewAnswered(lexeme: 'word-${story % 40}|NOUN', correct: story.isEven),
          ].indexed)
            EventsCompanion.insert(
              uuid: '$story-$index',
              type: event.type,
              course: course,
              storyId: Value(event.storyId),
              payload: event.payload,
              occurredAt: moment.add(Duration(days: story ~/ 5)),
              localDay: LocalDay.of(moment.add(Duration(days: story ~/ 5))),
              appBuild: 1,
            ),
      ]);
    });
    asked.times = 0;
    await ProgressProjector(database).rebuild();
    expect(asked.times, lessThan(20), reason: '${stories * 10} events');

    final progress = await database.select(database.storyProgress).get();
    expect(progress, hasLength(stories));
    expect(progress.map((story) => (story.state, story.completedCount)).toSet(), {(StoryState.completed, 1)});
    expect(await database.select(database.lexemeState).get(), hasLength(40));
    final days = await database.select(database.dailyActivity).get();
    expect(days, hasLength(stories ~/ 5));
    expect(days.map((day) => (day.storiesCompleted, day.reviewsDone)).toSet(), {(5, 5)});
  });

  test('once the phone has not said which version this is, the next event asks it again', () async {
    var asked = 0;
    final container = ProviderContainer(
      overrides: [
        envProvider.overrideWithValue(
          Env(
            environment: AppEnvironment.dev,
            apiBase: Uri.parse('http://server.test'),
            contentBase: Uri.parse('http://server.test/content'),
            siteBase: Uri.parse('http://site.test'),
            course: course,
            androidAds: (card: 'card', interstitial: 'interstitial'),
            iosAds: (card: 'card', interstitial: 'interstitial'),
          ),
        ),
        databaseProvider.overrideWithValue(database),
        appVersionProvider.overrideWith((ref) async {
          if (asked++ == 0) throw StateError('no answer');
          return (name: '1.2.3', build: 8);
        }),
      ],
    );
    addTearDown(container.dispose);
    // Somebody listens to it for as long as the app runs, as start.dart does.
    container.listen(appVersionProvider, (_, _) {}, onError: (_, _) {});
    final log = container.read(eventLogProvider);
    await expectLater(log.append(const StoryOpened('s')), throwsStateError);
    expect(await database.select(database.events).get(), isEmpty);
    await log.append(const StoryOpened('s'));
    expect((await database.select(database.events).getSingle()).appBuild, 8);
  });

  test('events that belong together are written together or not at all', () async {
    const first = QuizAnswered('s', kind: QuizItemKind.question, index: 0, correct: true);
    const second = QuizCompleted('s', correct: 1, total: 1);
    await log.appendAll(const [first, second]);
    final rows = await database.select(database.events).get();
    expect([for (final row in rows) row.type], [EventType.quizAnswered, EventType.quizCompleted]);
    expect(rows.first.occurredAt, rows.last.occurredAt);
    expect(rows.first.uuid, isNot(rows.last.uuid));
    // The second one cannot be worked out any more.
    await database.customStatement('DROP TABLE story_progress');
    await expectLater(log.appendAll(const [first, second]), throwsException);
    expect(await database.select(database.events).get(), hasLength(2));
  });

  test('when what follows from an event cannot be written, the event is not there either', () async {
    await database.customStatement('DROP TABLE story_progress');
    await expectLater(log.append(const StoryOpened('s')), throwsException);
    expect(await database.select(database.events).get(), isEmpty);
  });
}

/// Counts what is asked of the database.
class _Asked extends QueryInterceptor {
  int times = 0;

  @override
  Future<List<Map<String, Object?>>> runSelect(QueryExecutor executor, String statement, List<Object?> args) {
    times++;
    return super.runSelect(executor, statement, args);
  }

  @override
  Future<int> runInsert(QueryExecutor executor, String statement, List<Object?> args) {
    times++;
    return super.runInsert(executor, statement, args);
  }

  @override
  Future<int> runUpdate(QueryExecutor executor, String statement, List<Object?> args) {
    times++;
    return super.runUpdate(executor, statement, args);
  }

  @override
  Future<int> runDelete(QueryExecutor executor, String statement, List<Object?> args) {
    times++;
    return super.runDelete(executor, statement, args);
  }

  @override
  Future<void> runCustom(QueryExecutor executor, String statement, List<Object?> args) {
    times++;
    return super.runCustom(executor, statement, args);
  }

  @override
  Future<void> runBatched(QueryExecutor executor, BatchedStatements statements) {
    times++;
    return super.runBatched(executor, statements);
  }
}
