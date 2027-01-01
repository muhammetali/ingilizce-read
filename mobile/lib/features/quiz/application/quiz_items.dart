import 'dart:convert';
import 'dart:math';

import 'package:api_client/api_client.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:litline/core/config/questions.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/progress/local_day.dart';
import 'package:litline/core/progress/met_word.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:reader/reader.dart';

/// Something the quiz asks.
@immutable
sealed class QuizItem {
  const QuizItem({required this.index, required this.sentence, required this.options, required this.answer});

  /// The place in the published story: among the questions of its kind, or among the sentences.
  final int index;

  /// Where the story says it, or what is heard.
  final ReaderSentence sentence;

  /// In the order they are shown.
  final List<String> options;

  /// Which of them is right.
  final int answer;

  QuizItemKind get kind;

  /// The word that is asked for.
  MetWord? get word => null;
}

/// Whether the story was understood.
class StoryQuestion extends QuizItem {
  const StoryQuestion({
    required super.index,
    required super.sentence,
    required super.options,
    required super.answer,
    required this.prompt,
    required this.promptTranslation,
    required this.explanation,
  });

  final String prompt;
  final String promptTranslation;

  /// In the reader's language.
  final String explanation;

  @override
  QuizItemKind get kind => QuizItemKind.question;
}

/// What a word means in its sentence.
class WordQuestion extends QuizItem {
  const WordQuestion({
    required super.index,
    required super.sentence,
    required super.options,
    required super.answer,
    required this.place,
    required this.word,
  });

  final TokenRef place;
  @override
  final MetWord word;

  @override
  QuizItemKind get kind => QuizItemKind.word;
}

/// Which sentence was heard.
class ListeningQuestion extends QuizItem {
  const ListeningQuestion({
    required super.index,
    required super.sentence,
    required super.options,
    required super.answer,
    required this.clip,
  });

  final AudioClip clip;

  @override
  QuizItemKind get kind => QuizItemKind.listening;
}

/// How many of the published questions about words are asked.
const wordQuestions = 2;

/// Shorter sentences are too easy to tell apart.
const _leastWordsToHear = 4;

/// The quiz of a story: whether it was understood, then what its words mean, and in the end one sentence to recognise.
/// Words that the reader has [lookedUp] come first. Which sentence is heard depends on the story and the [day]; the
/// options are mixed by [random].
List<QuizItem> quizItems(
  OpenStory opened, {
  required Set<String> lookedUp,
  required LocalDay day,
  required Random random,
}) => [
  for (final (index, question) in opened.pack.base.questions.indexed) _storyQuestion(opened, index, question, random),
  ..._wordQuestions(opened, lookedUp, random),
  ?_listeningQuestion(opened, day, random),
];

StoryQuestion _storyQuestion(OpenStory opened, int index, BaseQuestion question, Random random) {
  final help = opened.pack.support.questions[index];
  final (options, answer) = question.kind == BaseQuestionKind.trueFalse
      // Everyone expects these two in this order.
      ? (question.options, question.answer)
      : _mixed(question.options, question.answer, random);
  return StoryQuestion(
    index: index,
    sentence: opened.story.sentences[question.evidenceSentence],
    options: options,
    answer: answer,
    prompt: question.prompt,
    promptTranslation: help.prompt,
    explanation: help.explanation,
  );
}

List<WordQuestion> _wordQuestions(OpenStory opened, Set<String> lookedUp, Random random) {
  final all = <WordQuestion>[];
  for (final (index, item) in opened.pack.support.vocabItems.indexed) {
    final place = TokenRef(item.sentenceIndex, item.tokenIndex);
    final word = metWord(opened, place);
    // A name; the publisher does not ask for them.
    if (word == null) continue;
    final (options, answer) = _mixed(item.options, item.answer, random);
    all.add(
      WordQuestion(
        index: index,
        sentence: opened.story.sentences[place.sentence],
        options: options,
        answer: answer,
        place: place,
        word: word,
      ),
    );
  }
  bool wasLookedUp(WordQuestion question) => lookedUp.contains(question.word.lexeme);
  return [...all.where(wasLookedUp), ...all.where((question) => !wasLookedUp(question))].take(wordQuestions).toList();
}

/// Null when the story has too few sentences that differ.
ListeningQuestion? _listeningQuestion(OpenStory opened, LocalDay day, Random random) {
  final story = opened.story;
  final byText = {for (final sentence in story.sentences.reversed) sentence.text: sentence};
  final sentences = byText.values.toList().reversed.toList();
  final longEnough = [
    for (final sentence in sentences)
      if (sentence.tokens.length >= _leastWordsToHear) sentence,
  ];
  if (longEnough.isEmpty || sentences.length <= wrongOptions) return null;
  final ofTheDay = _seeded('${opened.row.id} ${day.iso}');
  final heard = longEnough[ofTheDay.nextInt(longEnough.length)];
  int difference(ReaderSentence other) => (other.tokens.length - heard.tokens.length).abs();
  // Mixed before they are sorted, so that it is chance that decides between equally long ones.
  final others = [
    for (final sentence in sentences)
      if (sentence != heard) (sentence, ofTheDay.nextDouble()),
  ]..sort((a, b) => _firstOf(difference(a.$1).compareTo(difference(b.$1)), a.$2.compareTo(b.$2)));
  final (options, answer) = _mixed(
    [heard.text, for (final (sentence, _) in others.take(wrongOptions)) sentence.text],
    0,
    random,
  );
  return ListeningQuestion(
    index: heard.index,
    sentence: heard,
    options: options,
    answer: answer,
    clip: story.clipOf(heard.index),
  );
}

int _firstOf(int order, int otherwise) => order == 0 ? otherwise : order;

(List<String> options, int answer) _mixed(List<String> options, int answer, Random random) {
  final order = [for (var i = 0; i < options.length; i++) i]..shuffle(random);
  return ([for (final place in order) options[place]], order.indexOf(answer));
}

/// The same for the same [text] on every phone and in every run.
Random _seeded(String text) {
  final [a, b, c, d, ...] = sha256.convert(utf8.encode(text)).bytes;
  return Random(a << 24 | b << 16 | c << 8 | d);
}
