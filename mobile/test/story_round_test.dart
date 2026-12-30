import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/new_words.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/progress/story_round.dart';

import 'support/app.dart';
import 'support/fake_content.dart';

MetWord met(String lexeme, String sentence, int start, int end) => MetWord(
  lexeme: lexeme,
  sentence: 0,
  token: 0,
  sentenceText: sentence,
  tokenStart: start,
  tokenEnd: end,
  contextGloss: 'anlam',
  lexemeGloss: 'anlam',
);

void main() {
  test('a round is what happened with the story since it was finished last', () async {
    final container = appContainer(FakeContent());
    final log = container.read(eventLogProvider);
    final rounds = container.read(storyRoundsProvider);
    WordTapped look(String story, String lexeme) =>
        WordTapped(story, sentence: 0, token: 0, word: met(lexeme, 'The bus', 4, 7));
    Future<List<Object>> current() async {
      final round = await rounds.current('one');
      return [round.time.inSeconds, for (final word in round.words) word.lexeme];
    }

    expect(await current(), [0]);
    for (final event in [
      const StoryOpened('one'),
      look('one', 'bus|NOUN'),
      const WordTapped('one', sentence: 0, token: 1, word: null),
      const ActiveTime(seconds: 40, screen: ActiveScreen.reader, storyId: 'one'),
      // Another day, another story in between, and time that belongs to none.
      look('two', 'cat|NOUN'),
      const ActiveTime(seconds: 500, screen: ActiveScreen.reader, storyId: 'two'),
      const ActiveTime(seconds: 500, screen: ActiveScreen.review),
      look('one', 'get|VERB'),
      look('one', 'bus|NOUN'),
      const ActiveTime(seconds: 30, screen: ActiveScreen.reader, storyId: 'one'),
    ]) {
      await log.append(event);
    }
    expect(await current(), [70, 'bus|NOUN', 'get|VERB', 'bus|NOUN']);
    await log.append(const StoryCompleted('one', mode: ReadingMode.listen, seconds: 70));
    // The quiz is not reading.
    await log.append(const ActiveTime(seconds: 90, screen: ActiveScreen.quiz, storyId: 'one'));
    expect(await current(), [0]);
    await log.append(look('one', 'the|DET'));
    expect(await current(), [0, 'the|DET']);
  });

  test('the words that were looked up in a story, in whichever round', () async {
    final container = appContainer(FakeContent());
    final log = container.read(eventLogProvider);
    WordTapped look(String story, String lexeme) =>
        WordTapped(story, sentence: 0, token: 0, word: met(lexeme, 'The bus', 4, 7));
    await log.appendAll([
      look('one', 'bus|NOUN'),
      const WordTapped('one', sentence: 0, token: 1, word: null),
      const StoryCompleted('one', mode: ReadingMode.listen, seconds: 70),
      look('two', 'cat|NOUN'),
      look('one', 'get|VERB'),
      look('one', 'bus|NOUN'),
    ]);
    expect(await container.read(storyRoundsProvider).lookedUp('one'), {'bus|NOUN', 'get|VERB'});
  });

  test('new words are those that the story brought in today', () async {
    final container = appContainer(FakeContent());
    final log = container.read(eventLogProvider);
    Future<void> look(DateTime at, String story, String lexeme, int start, int end) => withClock(
      Clock.fixed(at),
      () => log.append(WordTapped(story, sentence: 0, token: 0, word: met(lexeme, 'The bus is late.', start, end))),
    );
    final evening = DateTime(2027, 3, 1, 23);
    await look(evening.subtract(const Duration(days: 1)), 'one', 'be|AUX', 8, 10);
    await look(evening, 'one', 'late|ADJ', 11, 15);
    await look(evening, 'two', 'bus|NOUN', 4, 7);
    // After midnight, but before the day of the reader ends.
    await look(DateTime(2027, 3, 2, 1), 'one', 'the|DET', 0, 3);
    await look(DateTime(2027, 3, 2, 1), 'one', 'be|AUX', 8, 10);
    final words = container.read(newWordsProvider);
    Future<List<String>> at(DateTime moment) => withClock(Clock.fixed(moment), () => words.todayFrom('one'));
    expect(await at(DateTime(2027, 3, 2, 2)), ['late', 'the']);
    expect(await at(DateTime(2027, 3, 2, 5)), isEmpty);
  });

  test('a word is shown without the capital that only its place gives it', () {
    expect(met('this|PRON', 'This is my bus.', 0, 4).word, 'this');
    expect(met('Monday|PROPN', 'Monday is a day.', 0, 6).word, 'Monday');
    expect(met('I|PRON', 'Here I am.', 5, 6).word, 'I');
    expect(met('get|VERB', 'Deniz gets on.', 6, 10).word, 'gets');
  });
}
