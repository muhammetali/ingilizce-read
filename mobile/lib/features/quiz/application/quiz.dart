import 'dart:async';
import 'dart:math';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/content/catalog_store.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/device/players.dart';
import 'package:litline/core/error_log.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/local_day.dart';
import 'package:litline/core/progress/new_words.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/progress/story_round.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/features/quiz/application/level_advice.dart';
import 'package:litline/features/quiz/application/quiz_items.dart';
import 'package:reader/reader.dart';

/// What follows from a quiz.
@immutable
class QuizOutcome {
  const QuizOutcome({required this.newWords, required this.nextStoryId, this.advice});

  /// The words that the story has brought into the review.
  final List<String> newWords;

  /// Null after the last story of a level.
  final String? nextStoryId;

  /// Null when the level suits the reader, and when they have answered it.
  final LevelAdvice? advice;
}

/// A quiz while it is answered, and when it is over.
@immutable
class Quiz {
  const Quiz({
    required this.opened,
    required this.items,
    this.answers = const [],
    this.shown = 0,
    this.outcome,
    this.isUnwritten = false,
  });

  final OpenStory opened;
  final List<QuizItem> items;

  /// The options that were chosen, question by question.
  final List<int> answers;

  /// Which question is on the screen; none any more when it is over.
  final int shown;

  /// Null until the last answer has been written down.
  final QuizOutcome? outcome;

  /// Whether the answers could not be written down. They are still here, and can be written again.
  final bool isUnwritten;

  QuizItem get item => items[shown];

  /// The answer to [item]; null while it is open.
  int? get answer => answers.elementAtOrNull(shown);
  bool get isAnswered => answers.length == items.length;

  /// Whether answers would be lost now.
  bool get isUnderWay => answers.isNotEmpty && (!isAnswered || isUnwritten);
  bool get isOver => shown == items.length;

  bool isRight(int index) => answers[index] == items[index].answer;
  int get rightAnswers => [
    for (var i = 0; i < answers.length; i++)
      if (isRight(i)) i,
  ].length;
  List<QuizItem> get missed => [
    for (final (index, item) in items.indexed)
      if (!isRight(index)) item,
  ];

  Quiz _having({List<int>? answers, int? shown, QuizOutcome? outcome, bool? isUnwritten}) => Quiz(
    opened: opened,
    items: items,
    answers: answers ?? this.answers,
    shown: shown ?? this.shown,
    outcome: outcome ?? this.outcome,
    isUnwritten: isUnwritten ?? this.isUnwritten,
  );
}

/// Asks about a story. The answers are written down together when all are given: whoever leaves before has answered
/// nothing. Where that fails, the quiz says so and keeps them for [QuizNotifier.writeAgain].
class QuizNotifier extends AsyncNotifier<Quiz> {
  QuizNotifier(this._storyId);

  final String _storyId;
  late ClipPlayer _player;

  @override
  Future<Quiz> build() async {
    final preferences = ref.read(preferencesProvider);
    final opened = await ref.read(storyOpenerProvider).open(_storyId, wantedVoice: preferences.voice);
    final lookedUp = await ref.read(storyRoundsProvider).lookedUp(_storyId);
    // The reader has left meanwhile.
    if (!ref.mounted) throw const CancelledFailure();
    final player = _player = ref.read(clipPlayerProvider)();
    ref.onDispose(() => unawaited(player.dispose()));
    final canBeHeard = await _load(player, opened, preferences.speedFor(opened.row.levelCode));
    final items = [
      for (final item in quizItems(
        opened,
        lookedUp: lookedUp,
        day: LocalDay.of(clock.now()),
        random: ref.read(quizRandomProvider),
      ))
        if (canBeHeard || item is! ListeningQuestion) item,
    ];
    if (items.isEmpty) throw IntegrityFailure(_storyId);
    return Quiz(opened: opened, items: items);
  }

  /// Without its sound a story still has questions to ask.
  Future<bool> _load(ClipPlayer player, OpenStory opened, ReadingSpeed speed) async {
    try {
      await player.load(opened.audio);
      await player.setSpeed(speed.rate);
      return true;
    } on Object catch (error, stack) {
      logError(error, stack);
      return false;
    }
  }

  /// Whether the sentence is being heard.
  Stream<bool> get audible => _player.audible;

  /// Plays the sentence from its start. Says whether it can be heard.
  Future<bool> listen(ListeningQuestion question) async {
    var isHeard = false;
    final isWhole = await attempt(_player.play(question.clip).then((heard) => isHeard = heard));
    return isWhole && isHeard;
  }

  void stopListening() => unawaited(_player.stop());

  void answer(int option) {
    final quiz = state.requireValue;
    if (quiz.answer != null) return;
    unawaited(_player.stop());
    final answered = quiz._having(answers: [...quiz.answers, option]);
    state = AsyncData(answered);
    if (answered.isAnswered) unawaited(_conclude(answered));
  }

  void goOn() {
    final quiz = state.requireValue;
    if (quiz.answer != null) state = AsyncData(quiz._having(shown: quiz.shown + 1));
  }

  /// Writes the answers down once more, after that has failed.
  void writeAgain() {
    final quiz = state.requireValue;
    if (!quiz.isUnwritten) return;
    final again = quiz._having(isUnwritten: false);
    state = AsyncData(again);
    unawaited(_conclude(again));
  }

  Future<void> _conclude(Quiz quiz) async {
    final log = ref.read(eventLogProvider);
    final words = ref.read(newWordsProvider);
    final catalog = ref.read(catalogStoreProvider);
    final adviser = ref.read(levelAdviserProvider);
    try {
      await log.appendAll([
        for (final (index, item) in quiz.items.indexed)
          QuizAnswered(_storyId, kind: item.kind, index: item.index, correct: quiz.isRight(index), word: item.word),
        QuizCompleted(_storyId, correct: quiz.rightAnswers, total: quiz.items.length),
      ]);
    } on Object catch (error, stack) {
      // Nothing of it is written. The reader is told, and nothing is shown that would follow from it.
      logError(error, stack);
      if (ref.mounted) state = AsyncData(state.requireValue._having(isUnwritten: true));
      return;
    }
    var outcome = const QuizOutcome(newWords: [], nextStoryId: null);
    try {
      outcome = QuizOutcome(
        newWords: await words.todayFrom(_storyId),
        nextStoryId: (await catalog.nextStory(quiz.opened.row))?.id,
        advice: await adviser.advice(),
      );
    } on Object catch (error, stack) {
      // The answers are written. The reader still wants to know how it went.
      logError(error, stack);
    }
    if (ref.mounted) state = AsyncData(state.requireValue._having(outcome: outcome));
  }

  /// The answer to the advice has been written down. Whoever takes it goes on in the other level.
  Future<void> adviceAnswered({required bool isTaken}) async {
    final QuizOutcome(:advice, :newWords, :nextStoryId) = state.requireValue.outcome!;
    if (advice == null) return;
    var next = nextStoryId;
    if (isTaken) {
      final story = ref.read(catalogStoreProvider).firstUnread(course: ref.read(envProvider).course, level: advice.to);
      next = (await story)?.id;
    }
    if (!ref.mounted) return;
    state = AsyncData(
      state.requireValue._having(
        outcome: QuizOutcome(newWords: newWords, nextStoryId: next),
      ),
    );
  }
}

/// Its error is a [Failure], or something worse when the database of the phone cannot be read.
final quizProvider = AsyncNotifierProvider.autoDispose.family<QuizNotifier, Quiz, String>(
  QuizNotifier.new,
  retry: (_, _) => null,
);

/// Mixes the options.
final quizRandomProvider = Provider<Random>((ref) => Random());
