import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/content/catalog_sync.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/progress/local_day.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/features/quiz/application/quiz_items.dart';

import 'support/app.dart';
import 'support/fake_content.dart';
import 'support/quiz_story.dart';

const today = LocalDay.stored('2027-01-04');

void main() {
  /// The story as the app opens it, with [change] applied to its layers.
  Future<OpenStory> opened({void Function(Map<String, Json> layers)? change, String id = 'story-1'}) async {
    final content = FakeContent();
    final container = appContainer(content);
    final layers = quizStory();
    change?.call(layers);
    content.publish(content.stories(9, layers: layers));
    await container.read(catalogSyncProvider.notifier).again();
    return container.read(storyOpenerProvider).open(id);
  }

  List<QuizItem> ask(OpenStory story, {Set<String> lookedUp = const {}, LocalDay day = today, int seed = 1}) =>
      quizItems(story, lookedUp: lookedUp, day: day, random: Random(seed));

  List<String> wordsOf(List<QuizItem> items) => [
    for (final item in items)
      if (item is WordQuestion) item.word.word,
  ];
  ListeningQuestion heardIn(List<QuizItem> items) => items.whereType<ListeningQuestion>().single;

  test('asks about the story first, then about two words, and lets a sentence be heard last', () async {
    final items = ask(await opened());
    expect(
      [for (final item in items) item.kind],
      [
        QuizItemKind.question,
        QuizItemKind.question,
        QuizItemKind.question,
        QuizItemKind.word,
        QuizItemKind.word,
        QuizItemKind.listening,
      ],
    );
    expect([for (final item in items.take(3)) item.index], [0, 1, 2]);
    final question = items.first as StoryQuestion;
    expect(
      (question.prompt, question.promptTranslation, question.sentence.text, question.explanation),
      ('What does Deniz buy?', 'Deniz ne alır?', 'Deniz buys a ticket.', 'Bilet alır.'),
    );
  });

  test('mixes the options and still knows the right one', () async {
    final story = await opened();
    final right = ['A ticket', 'The driver', 'The bus', 'bilet', 'şoför'];
    final places = {for (final _ in right) <int>{}};
    for (var seed = 0; seed < 40; seed++) {
      final items = ask(story, seed: seed);
      for (final (index, answer) in right.indexed) {
        expect(items[index].options[items[index].answer], answer);
        expect(items[index].options.toSet(), hasLength(3));
        places.elementAt(index).add(items[index].answer);
      }
      expect(items.last.options[items.last.answer], items.last.sentence.text);
    }
    expect(places, everyElement({0, 1, 2}));
  });

  test('true and false keep their places', () async {
    final story = await opened(
      change: (layers) {
        final questions = layers['base']!['questions']! as List<Object?>;
        questions.first = <String, Object?>{
          ...questions.first! as Json,
          'kind': 'true_false',
          'options': ['True', 'False'],
          'answer': 1,
        };
      },
    );
    for (var seed = 0; seed < 20; seed++) {
      final question = ask(story, seed: seed).first;
      expect(question.options, ['True', 'False']);
      expect(question.answer, 1);
    }
  });

  group('the words', () {
    test('come in the order of the publisher', () async {
      expect(wordsOf(ask(await opened())), ['ticket', 'driver']);
    });

    test('that were looked up come first', () async {
      final story = await opened();
      expect(wordsOf(ask(story, lookedUp: {'bag|NOUN'})), ['bag', 'ticket']);
      expect(wordsOf(ask(story, lookedUp: {'bag|NOUN', 'late|NOUN', 'driver|NOUN'})), ['driver', 'late']);
      expect(wordsOf(ask(story, lookedUp: {'nobody|NOUN'})), ['ticket', 'driver']);
    });

    test('bring what the review needs to know', () async {
      final word = ask(await opened()).whereType<WordQuestion>().first.word;
      expect(
        (word.lexeme, word.sentence, word.token, word.contextGloss, word.lexemeGloss),
        ('ticket|NOUN', 0, 3, 'ticket (tr)', 'ticket|NOUN (tr)'),
      );
    });
  });

  group('the sentence that is heard', () {
    test('is the same on the same day, whatever the options do', () async {
      final story = await opened();
      final sentences = {for (var seed = 0; seed < 20; seed++) heardIn(ask(story, seed: seed)).index};
      expect(sentences, hasLength(1));
      final others = [for (var seed = 0; seed < 20; seed++) heardIn(ask(story, seed: seed)).options.toSet()];
      expect(others, everyElement(others.first));
    });

    test('changes with the day and with the story', () async {
      final story = await opened();
      final days = {for (var day = 0; day < 30; day++) heardIn(ask(story, day: today.plus(day))).index};
      expect(days, {0, 1, 3, 4, 5}, reason: 'every sentence with at least four words comes, and no shorter one');
      final stories = <int>{};
      for (var number = 1; number <= 9; number++) {
        stories.add(heardIn(ask(await opened(id: 'story-$number'))).index);
      }
      expect(stories.length, greaterThan(1));
    });

    test('stands beside the two sentences nearest in length', () async {
      final story = await opened();
      for (var day = 0; day < 30; day++) {
        final heard = heardIn(ask(story, day: today.plus(day)));
        int length(String text) => story.story.sentences.firstWhere((sentence) => sentence.text == text).tokens.length;
        final own = heard.sentence.tokens.length;
        final offered = [for (final text in heard.options) (length(text) - own).abs()]..sort();
        final all = [for (final sentence in story.story.sentences) (sentence.tokens.length - own).abs()]..sort();
        expect(offered, all.take(3));
      }
    });

    test('is cut out of the narration', () async {
      final story = await opened();
      final heard = heardIn(ask(story));
      expect(heard.clip, story.story.clipOf(heard.index));
    });

    test('is never offered twice, and a story of too few sentences has none', () async {
      /// The first sentence stands at [places] as well.
      Future<List<QuizItem>> repeatedAt(List<int> places) async => ask(
        await opened(
          change: (layers) {
            for (final layer in layers.values) {
              final sentences = layer['sentences']! as List<Object?>;
              for (final place in places) {
                final first = sentences.first;
                sentences[place] = first is Json ? <String, Object?>{...first, 'index': place} : first;
              }
            }
          },
        ),
      );
      final tooFew = await repeatedAt([1, 3, 4, 5]);
      expect(tooFew.whereType<ListeningQuestion>(), isEmpty);
      expect(tooFew, hasLength(5));
      expect(heardIn(await repeatedAt([1, 3])).options.toSet(), hasLength(3));
    });
  });
}
