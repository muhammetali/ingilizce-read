import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/progress/event_log.dart';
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

  test('a word is shown without the capital that only its place gives it', () {
    expect(met('this|PRON', 'This is my bus.', 0, 4).word, 'this');
    expect(met('Monday|PROPN', 'Monday is a day.', 0, 6).word, 'Monday');
    expect(met('I|PRON', 'Here I am.', 5, 6).word, 'I');
    expect(met('get|VERB', 'Deniz gets on.', 6, 10).word, 'gets');
  });
}
