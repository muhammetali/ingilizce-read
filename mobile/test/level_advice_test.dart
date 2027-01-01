import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/app/start.dart';
import 'package:litline/core/content/catalog_store.dart';
import 'package:litline/core/content/catalog_sync.dart';
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/features/quiz/application/level_advice.dart';

import 'support/app.dart';
import 'support/fake_content.dart';

MetWord metWord(String lexeme) => MetWord(
  lexeme: lexeme,
  sentence: 0,
  token: 0,
  sentenceText: 'A word.',
  tokenStart: 2,
  tokenEnd: 6,
  contextGloss: 'kelime',
  lexemeGloss: 'kelime',
);

void main() {
  group('the stories of a level', () {
    LevelFit fit(List<(double lookedUp, double? quiz)> last) =>
        fitOf([for (final (lookedUp, quiz) in last) FirstReading(lookedUp: lookedUp, quiz: quiz)]);
    LevelFit fitOfEach(double lookedUp, double? quiz) => fit(List.filled(3, (lookedUp, quiz)));

    test('are too easy when hardly a word is looked up and the quizzes go well', () {
      expect(fitOfEach(0.019, 0.8), LevelFit.tooEasy);
      expect(fitOfEach(0.02, 0.8), LevelFit.right);
      expect(fitOfEach(0.019, 0.79), LevelFit.right);
    });

    test('are too hard when many words are looked up or the quizzes go badly', () {
      expect(fitOfEach(0.151, 1), LevelFit.tooHard);
      expect(fitOfEach(0.15, 1), LevelFit.right);
      expect(fitOfEach(0, 0.49), LevelFit.tooHard);
      expect(fitOfEach(0.1, 0.5), LevelFit.right);
    });

    test('are judged without quizzes when there were none, and by those that there were', () {
      expect(fitOfEach(0, null), LevelFit.tooEasy);
      expect(fitOfEach(0.2, null), LevelFit.tooHard);
      expect(fit([(0, null), (0, 0.4), (0, null)]), LevelFit.tooHard);
      expect(fit([(0, null), (0, 0.9), (0, null)]), LevelFit.tooEasy);
    });

    test('are judged by their average, and not before there are three', () {
      expect(fit([(0.4, 1), (0.05, 1), (0.03, 1)]), LevelFit.tooHard);
      expect(fit([(0.4, 1), (0.01, 1), (0.01, 1)]), LevelFit.right);
      expect(fit([(0, 1), (0, 1)]), LevelFit.right);
      expect(fit([]), LevelFit.right);
    });
  });

  group('the advice', () {
    // Eleven stories of twelve words at A1, three at A2, and nothing to read at B1.
    late ProviderContainer container;
    setUp(() async {
      final content = FakeContent();
      content.publish(content.levels({'A1': 11, 'A2': 3, 'B1': 0}));
      container = appContainer(content);
      await prepare(container);
      expect(await container.read(catalogSyncProvider.future), isNull);
    });

    Future<void> write(List<ProgressEvent> events) => container.read(eventLogProvider).appendAll(events);
    Future<void> start(String level) => write([OnboardingCompleted(level: level, dailyGoalMinutes: 10)]);

    /// Reads stories to the end, looking [words] up in each.
    Future<void> read(Iterable<String> stories, {int words = 0, int? right}) async {
      for (final story in stories) {
        await write([
          StoryOpened(story),
          for (var word = 0; word < words; word++)
            WordTapped(story, sentence: 0, token: word, word: metWord('word$word|NOUN')),
          StoryCompleted(story, mode: ReadingMode.listen, seconds: 60),
          if (right != null) QuizCompleted(story, correct: right, total: 5),
        ]);
      }
    }

    Iterable<String> a1(int from, int to) => [for (var number = from; number <= to; number++) 'A1-$number'];
    final a2 = [for (var number = 1; number <= 3; number++) 'A2-$number'];
    Future<(String, String, bool)?> advice() async {
      final advice = await container.read(levelAdviserProvider).advice();
      return advice == null ? null : (advice.from, advice.to, advice.isHarder);
    }

    test('is the next level when the stories are too easy, and the one before when they are too hard', () async {
      await start('A1');
      await read(a1(1, 2), right: 5);
      expect(await advice(), isNull);
      await read(a1(3, 3), right: 5);
      expect(await advice(), ('A1', 'A2', true));

      await write([const LevelChanged(from: 'A1', to: 'A2', reason: LevelChangeReason.suggested)]);
      expect(await advice(), isNull, reason: 'the stories of the other level say nothing about this one');
      await read(a2, words: 3);
      expect(await advice(), ('A2', 'A1', false));
    });

    test('is not given when there is nothing to read in that direction', () async {
      await start('A1');
      await read(a1(1, 3), words: 6, right: 0);
      expect(await advice(), isNull, reason: 'nothing is easier');
      await write([const LevelChanged(from: 'A1', to: 'A2', reason: LevelChangeReason.manual)]);
      await read(a2, right: 5);
      expect(await advice(), isNull, reason: 'the harder level is empty');
    });

    test('takes a story as finished when it was listened to, as everything else does', () async {
      await start('A1');
      for (final story in a1(1, 3)) {
        await write([StoryOpened(story), StoryCompleted(story, mode: ReadingMode.reread, seconds: 60)]);
      }
      expect(await advice(), isNull, reason: 'a round without translations finishes no story');
      await read(a1(1, 3));
      expect(await advice(), ('A1', 'A2', true));
    });

    test('follows the last three stories', () async {
      await start('A1');
      await read(a1(1, 3), words: 1);
      expect(await advice(), isNull);
      await read(a1(4, 6));
      expect(await advice(), ('A1', 'A2', true));
      await read(a1(7, 7), words: 4);
      expect(await advice(), isNull);
    });

    test('counts a word once, no names, and only what was looked up in the first round', () async {
      await start('A2');
      for (final story in a2) {
        await write([
          for (var time = 0; time < 5; time++) WordTapped(story, sentence: 0, token: 1, word: metWord('bus|NOUN')),
          for (var token = 0; token < 5; token++) WordTapped(story, sentence: 1, token: token, word: null),
          StoryCompleted(story, mode: ReadingMode.listen, seconds: 60),
          const QuizCompleted('A2-1', correct: 5, total: 5),
          for (var word = 0; word < 9; word++)
            WordTapped(story, sentence: 0, token: word, word: metWord('word$word|NOUN')),
          StoryCompleted(story, mode: ReadingMode.reread, seconds: 60),
        ]);
      }
      expect(await advice(), isNull, reason: 'one word of twelve');
    });

    test('goes by the first quiz of a story', () async {
      await start('A2');
      await read(a2, words: 1, right: 1);
      await write([for (final story in a2) QuizCompleted(story, correct: 5, total: 5)]);
      expect(await advice(), ('A2', 'A1', false));
    });

    test('starts anew after the level was chosen, also when it is chosen again', () async {
      await start('A1');
      await read(a1(1, 3), right: 5);
      await write([
        const LevelChanged(from: 'A1', to: 'A2', reason: LevelChangeReason.manual),
        const LevelChanged(from: 'A2', to: 'A1', reason: LevelChangeReason.manual),
      ]);
      await read(a1(1, 5), right: 5);
      expect(await advice(), isNull, reason: 'two are new, the others were read before');
      await read(a1(6, 6), right: 5);
      expect(await advice(), ('A1', 'A2', true));
    });

    test('leaves in peace for five stories whoever did not want it', () async {
      await start('A1');
      await read(a1(1, 3), right: 5);
      await write([const LevelKept(level: 'A1', offered: 'A2')]);
      expect(await advice(), isNull);
      await read(a1(4, 7), right: 5);
      await read(a1(1, 3), right: 5);
      expect(await advice(), isNull, reason: 'four new stories');
      await read(a1(8, 8), right: 5);
      expect(await advice(), ('A1', 'A2', true));
    });

    test('is still given in the other direction', () async {
      await start('A2');
      await write([const LevelKept(level: 'A2', offered: 'B1')]);
      await read(a2, words: 6);
      expect(await advice(), ('A2', 'A1', false));
    });
  });

  test('the first unread story of a level is the one to go on with', () async {
    final content = FakeContent();
    content.publish(content.levels({'A1': 2, 'A2': 1}));
    final container = appContainer(content);
    await prepare(container);
    expect(await container.read(catalogSyncProvider.future), isNull);
    Future<String?> first(String level) async =>
        (await container.read(catalogStoreProvider).firstUnread(course: course, level: level))?.id;
    expect((await first('A1'), await first('A2')), ('A1-1', 'A2-1'));
    final log = container.read(eventLogProvider);
    await log.append(const StoryOpened('A2-1'));
    await log.append(const StoryCompleted('A1-1', mode: ReadingMode.listen, seconds: 60));
    expect((await first('A1'), await first('A2')), ('A1-2', 'A2-1'));
    await log.append(const StoryCompleted('A1-2', mode: ReadingMode.listen, seconds: 60));
    expect(await first('A1'), isNull);
  });
}
