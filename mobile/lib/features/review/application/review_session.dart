import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/device/players.dart';
import 'package:litline/core/error_log.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/met_word.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/features/review/application/review_words.dart';
import 'package:litline/features/review/application/wrong_meanings.dart';
import 'package:reader/reader.dart';

/// A word that is asked, in the sentence it was met in.
@immutable
class ReviewCard {
  const ReviewCard({required this.word, required this.options, required this.sound});

  final MetWord word;

  /// What it could mean, the right meaning among them. Null when there are too few other words to choose wrong ones
  /// from: then the reader says whether they knew it.
  final List<String>? options;

  /// The sentence read aloud; null when its story is not on the phone.
  final ({AudioLocation audio, AudioClip clip, ReadingSpeed speed})? sound;

  /// The place of the right one among [options].
  int get answer => options!.indexOf(word.contextGloss);
}

/// The words of today while they are asked, and when all have been.
@immutable
class ReviewSession {
  const ReviewSession({
    required this.cards,
    this.answers = const [],
    this.shown = 0,
    this.chosen,
    this.isShown = false,
  });

  final List<ReviewCard> cards;

  /// Whether each word was known, as far as they have been asked.
  final List<bool> answers;

  /// Which card is on the screen; none any more when it is over.
  final int shown;

  /// The option that was chosen on [card].
  final int? chosen;

  /// Whether the meaning is shown of a card without options.
  final bool isShown;

  ReviewCard get card => cards[shown];
  bool get isOver => shown == cards.length;

  /// Whether the card on the screen is one that the reader judges by themselves.
  bool get isJudged => !isOver && card.options == null;
  int get known => answers.where((known) => known).length;

  /// The words that were not known. They are asked again tomorrow.
  List<MetWord> get missed => [
    for (final (index, known) in answers.indexed)
      if (!known) cards[index].word,
  ];
}

/// Asks the words of today one after the other. Every answer counts at once: whoever leaves keeps what they have done.
///
/// Each step is taken only from the state that shows its button. A button that is hit twice before the next card is
/// drawn therefore counts once, and never for a card that the reader has not seen.
class ReviewSessionNotifier extends AsyncNotifier<ReviewSession> {
  ClipPlayer? _player;
  AudioLocation? _loaded;

  @override
  Future<ReviewSession> build() async {
    ref.onDispose(() => unawaited(_player?.dispose()));
    final review = await _review();
    final random = ref.read(reviewRandomProvider);
    final stories = await _storiesOf(review.today);
    return ReviewSession(
      cards: [for (final word in review.today) _cardOf(word, stories[word.storyId], review.words, random)],
    );
  }

  /// As it is now. What the answers change does not come into a session that has begun.
  Future<Review> _review() {
    final found = Completer<Review>();
    final looking = ref.listen(reviewProvider, fireImmediately: true, (_, review) {
      if (found.isCompleted) return;
      switch (review) {
        case AsyncData(:final value):
          found.complete(value);
        case AsyncError(:final error, :final stackTrace):
          found.completeError(error, stackTrace);
        case AsyncLoading():
      }
    });
    ref.onDispose(() {
      if (!found.isCompleted) found.completeError(const CancelledFailure());
    });
    return found.future.whenComplete(looking.close);
  }

  /// Those of the stories that are on the phone.
  Future<Map<String, OpenStory>> _storiesOf(List<LexemeStateRow> words) async {
    final opener = ref.read(storyOpenerProvider);
    final voice = ref.read(preferencesProvider).voice;
    final ids = {for (final word in words) word.storyId};
    final opened = await Future.wait([for (final id in ids) opener.openStored(id, wantedVoice: voice)]);
    // The reader has left meanwhile.
    if (!ref.mounted) throw const CancelledFailure();
    return {for (final story in opened) ?story?.row.id: ?story};
  }

  ReviewCard _cardOf(LexemeStateRow row, OpenStory? story, List<LexemeStateRow> all, Random random) {
    final word = row.met;
    final pos = lexemeParts(row.lexeme).pos;
    bool isOther(String lexeme) => lexeme != row.lexeme && lexemeParts(lexeme).pos == pos;
    final wrong = wrongMeanings(
      [word.contextGloss, word.lexemeGloss],
      sources: [
        [
          for (final other in all)
            if (isOther(other.lexeme)) other.lexemeGloss,
        ],
        [
          for (final MapEntry(:key, :value) in (story?.pack.support.lexemes ?? const {}).entries)
            if (isOther(key)) value.gloss,
        ],
      ],
      random: random,
    );
    return ReviewCard(
      word: word,
      options: wrong == null ? null : ([word.contextGloss, ...wrong]..shuffle(random)),
      sound: _soundOf(word, story),
    );
  }

  ({AudioLocation audio, AudioClip clip, ReadingSpeed speed})? _soundOf(MetWord word, OpenStory? story) {
    // A later version of the story may say something else there.
    if (story == null || story.story.sentences.elementAtOrNull(word.sentence)?.text != word.sentenceText) return null;
    return (
      audio: story.audio,
      clip: story.story.clipOf(word.sentence),
      speed: ref.read(preferencesProvider).speedFor(story.row.levelCode),
    );
  }

  /// Reads the sentence aloud. Gives back whether that was possible.
  Future<bool> listen() async {
    final sound = state.requireValue.card.sound!;
    final player = _player ??= ref.read(clipPlayerProvider)();
    var isHeard = false;
    final isWhole = await attempt(() async {
      if (_loaded?.path != sound.audio.path) {
        _loaded = null;
        await player.load(sound.audio);
        _loaded = sound.audio;
      }
      await player.setSpeed(sound.speed.rate);
      // A reader who has left is told nothing.
      isHeard = !ref.mounted || await player.play(sound.clip);
    }());
    return isWhole && isHeard;
  }

  void choose(int option) {
    final session = state.requireValue;
    if (session.isOver || session.isJudged || session.chosen != null) return;
    final known = option == session.card.answer;
    state = AsyncData(
      ReviewSession(cards: session.cards, answers: [...session.answers, known], shown: session.shown, chosen: option),
    );
    _write(session.card, known: known);
  }

  /// Of a card without options.
  void showMeaning() {
    final session = state.requireValue;
    if (!session.isJudged) return;
    state = AsyncData(
      ReviewSession(cards: session.cards, answers: session.answers, shown: session.shown, isShown: true),
    );
  }

  /// What the reader says of a card without options.
  void judge({required bool known}) {
    final session = state.requireValue;
    if (!session.isJudged || !session.isShown) return;
    state = AsyncData(
      ReviewSession(cards: session.cards, answers: [...session.answers, known], shown: session.shown + 1),
    );
    _write(session.card, known: known);
  }

  void goOn() {
    final session = state.requireValue;
    if (session.chosen == null) return;
    state = AsyncData(ReviewSession(cards: session.cards, answers: session.answers, shown: session.shown + 1));
  }

  void _write(ReviewCard card, {required bool known}) {
    unawaited(_player?.stop());
    // A phone without room keeps nothing of it; the word is asked again another day.
    unawaited(attempt(ref.read(eventLogProvider).append(ReviewAnswered(lexeme: card.word.lexeme, correct: known))));
  }
}

/// Fails only when the database of the phone cannot be read.
final reviewSessionProvider = AsyncNotifierProvider.autoDispose<ReviewSessionNotifier, ReviewSession>(
  ReviewSessionNotifier.new,
  retry: (_, _) => null,
);

/// Chooses the wrong meanings and mixes the options.
final reviewRandomProvider = Provider<Random>((ref) => Random());
