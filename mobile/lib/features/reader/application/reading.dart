import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/remote_config.dart';
import 'package:litline/core/content/story_ahead.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/device/players.dart';
import 'package:litline/core/device/screen_light.dart';
import 'package:litline/core/error_log.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/progress/active_time.dart';
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/met_word.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/progress/story_places.dart';
import 'package:litline/core/progress/story_round.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:reader/reader.dart';

typedef StoryToRead = ({String storyId, bool fromStart});

/// A story while it is read.
@immutable
class Reading {
  const Reading({
    required this.opened,
    required this.controller,
    required this.isPlaying,
    required this.time,
    required this.isFirst,
    this.mode = ReadingMode.listen,
    this.translation,
    this.finished,
    this.isEndKept = true,
  });

  final OpenStory opened;
  final ReaderController controller;

  /// Whether the story is read aloud, the pauses between the sentences included.
  final ValueListenable<bool> isPlaying;

  /// How long the story has really been read.
  final ActiveTimeMeter time;

  /// Whether the reader has never opened a story before.
  final bool isFirst;
  final ReadingMode mode;

  /// How the translations are shown in this round alone. Null when that is as the reader always wants it.
  final TranslationMode? translation;

  /// What the reader did, once the last sentence has been heard.
  final StoryRound? finished;

  /// Whether the end of the story is written down. A phone without room keeps nothing of it, and the reader is told.
  final bool isEndKept;

  Reading _having({OpenStory? opened, TranslationMode? translation, StoryRound? finished, bool? isEndKept}) => Reading(
    opened: opened ?? this.opened,
    controller: controller,
    isPlaying: isPlaying,
    time: time,
    isFirst: isFirst,
    mode: mode,
    translation: translation ?? this.translation,
    finished: finished ?? this.finished,
    isEndKept: isEndKept ?? this.isEndKept,
  );

  /// The second round, with the text alone.
  Reading _again() => Reading(
    opened: opened,
    controller: controller,
    isPlaying: isPlaying,
    time: time,
    isFirst: false,
    mode: ReadingMode.reread,
    translation: TranslationMode.hidden,
  );
}

/// Opens a story where it was left, keeps its sound as the reader wants it, and writes down what the reader does.
class ReadingNotifier extends AsyncNotifier<Reading> {
  ReadingNotifier(this._which);

  /// How long the screen stays lit for a reader who is asked to tap for the next sentence and does not: time enough to
  /// look at the sentence and at what it means, and not a night for someone who has fallen asleep.
  static const tapPatience = Duration(minutes: 2);

  final StoryToRead _which;

  /// Of several wishes for another voice the last one counts.
  Object? _lastWish;
  bool _isFinished = false;

  /// The seconds of reading that the end of the story has taken from the meter and not written down yet.
  int _secondsOwed = 0;
  Future<bool>? _keeping;

  /// There while the screen is kept lit.
  ProviderSubscription<void>? _light;

  String get _storyId => _which.storyId;

  @override
  Future<Reading> build() async {
    final places = ref.read(storyPlacesProvider);
    final place = await places.of(_storyId);
    final isFirst = await places.areEmpty();
    final opened = await ref.read(storyOpenerProvider).open(_storyId, wantedVoice: ref.read(preferencesProvider).voice);
    // The reader has left meanwhile.
    if (!ref.mounted) throw const CancelledFailure();
    final reading = _begin(opened, isFirst: isFirst);
    final read = _which.fromStart ? 0 : place?.sentencesRead ?? 0;
    unawaited(_load(reading, startSentence: read, finishedSentences: read));
    _write(StoryOpened(_storyId));
    return reading;
  }

  Reading _begin(OpenStory opened, {required bool isFirst}) {
    final level = opened.row.levelCode;
    final preferences = ref.read(preferencesProvider);
    final time = ActiveTimeMeter();
    final controller = ReaderController(
      engine: ref.read(audioEngineProvider)(),
      words: ref.read(clipPlayerProvider)(),
      highlightLead: ref.read(remoteConfigProvider).highlightLead,
      pauseMode: preferences.pause,
      speed: preferences.speedFor(level).rate,
      onSentenceFinished: (sentence) =>
          _write(SentenceFinished(_storyId, sentence: sentence, mode: state.requireValue.mode)),
      onCompleted: () => unawaited(_finish()),
    );
    final isPlaying = ValueNotifier(false);
    controller.addListener(() => isPlaying.value = controller.isRunning);
    ref
      ..onDispose(() {
        controller.dispose();
        isPlaying.dispose();
      })
      ..listen(remoteConfigProvider, (_, config) => controller.highlightLead = config.highlightLead)
      ..listen(preferencesProvider.select((now) => now.pause), (_, pause) => controller.setPauseMode(pause))
      ..listen(preferencesProvider.select((now) => now.speedFor(level)), (_, speed) => controller.setSpeed(speed.rate))
      ..listen(preferencesProvider.select((now) => now.voice), (_, voice) => _changeVoice(voice));
    _lightFollows(controller);
    return Reading(opened: opened, controller: controller, isPlaying: isPlaying, time: time, isFirst: isFirst);
  }

  Future<void> _load(
    Reading reading, {
    required int startSentence,
    required int finishedSentences,
    bool autoPlay = false,
  }) => reading.controller.load(
    reading.opened.story,
    reading.opened.audio,
    words: reading.opened.words,
    startSentence: startSentence,
    finishedSentences: finishedSentences,
    autoPlay: autoPlay,
  );

  /// The story goes on with the old voice until the new one is there.
  Future<void> _changeVoice(String? voice) async {
    try {
      await _reopen((opener) => opener.open(_storyId, wantedVoice: voice));
    } on Failure catch (failure, stack) {
      logError(failure, stack);
    }
  }

  /// Fetches the story once more, because its sound cannot be opened. Throws a [Failure].
  Future<void> fetchAnew() =>
      _reopen((opener) => opener.openAnew(_storyId, wantedVoice: ref.read(preferencesProvider).voice), always: true);

  Future<void> _reopen(Future<OpenStory> Function(StoryOpener opener) open, {bool always = false}) async {
    final wish = _lastWish = Object();
    final opened = await open(ref.read(storyOpenerProvider));
    final before = state.value;
    if (!ref.mounted || before == null || !identical(wish, _lastWish)) return;
    final reading = before._having(opened: opened);
    state = AsyncData(reading);
    // A file is called by what is in it.
    if (!always && opened.audio.path == before.opened.audio.path) return;
    final controller = reading.controller;
    await _load(
      reading,
      startSentence: controller.currentSentence,
      finishedSentences: controller.finishedSentences,
      autoPlay: controller.isRunning,
    );
  }

  void lookUp(TokenRef place) => _write(
    WordTapped(_storyId, sentence: place.sentence, token: place.token, word: metWord(state.requireValue.opened, place)),
  );

  void revealTranslation(int sentence) => _write(TranslationRevealed(_storyId, sentence: sentence));

  /// In the second round the choice holds only until its end. Gives back whether it could be kept.
  Future<bool> showTranslation(TranslationMode mode) async {
    final reading = state.requireValue;
    if (reading.translation == null) {
      return attempt(ref.read(preferencesStoreProvider).choose(Choice.translation, mode));
    }
    state = AsyncData(reading._having(translation: mode));
    return true;
  }

  /// Begins the story once more, without its translations.
  Future<void> reread() async {
    final reading = state.requireValue._again();
    // What passed at the end of the story was not spent on reading.
    reading.time.resume();
    state = AsyncData(reading);
    _isFinished = false;
    await _load(reading, startSentence: 0, finishedSentences: 0);
  }

  /// Hearing the end a second time does not finish the story again.
  Future<void> _finish() async {
    if (_isFinished) return;
    _isFinished = true;
    final Reading(:mode, :opened, :time) = state.requireValue;
    // While the reader looks at the end of this story, and perhaps at its questions, the next one can arrive.
    unawaited(attempt(ref.read(storyAheadProvider).bringAfter(opened.row)));
    // Taken from the meter once: what cannot be written now is neither lost nor counted twice later.
    _secondsOwed += time.take();
    final (round, isKept) = await _writeEnd(mode);
    if (ref.mounted) state = AsyncData(state.requireValue._having(finished: round, isEndKept: isKept));
  }

  /// Writes down the time that was read and then the end itself. Gives back the round as the reader sees it, and whether
  /// its end is kept: a phone without room keeps nothing of it, and the story is over all the same.
  Future<(StoryRound, bool)> _writeEnd(ReadingMode mode) async {
    final log = ref.read(eventLogProvider);
    final owed = _secondsOwed;
    var isKept =
        owed == 0 ||
        await attempt(log.append(ActiveTime(seconds: owed, screen: ActiveScreen.reader, storyId: _storyId)));
    if (isKept) _secondsOwed -= owed;
    final written = await ref.read(storyRoundsProvider).current(_storyId);
    // The reader sees the time that was read, also when it is not written down yet.
    final round = isKept
        ? written
        : StoryRound(
            time: written.time + Duration(seconds: owed),
            words: written.words,
          );
    if (isKept) {
      isKept = await attempt(log.append(StoryCompleted(_storyId, mode: mode, seconds: round.time.inSeconds)));
    }
    return (round, isKept);
  }

  /// Tries once more to write down the end of the story. Gives back whether it is kept now. Two wishes at once are
  /// one attempt.
  Future<bool> keepEnd() => _keeping ??= _keepEnd().whenComplete(() => _keeping = null);

  Future<bool> _keepEnd() async {
    final before = state.requireValue;
    if (before.finished == null || before.isEndKept) return true;
    final (round, isKept) = await _writeEnd(before.mode);
    if (!isKept || !ref.mounted) return isKept;
    // Unless another round has begun meanwhile, which has its own end.
    final now = state.requireValue;
    if (now.finished != null) state = AsyncData(now._having(finished: round, isEndKept: true));
    return true;
  }

  /// The screen is kept lit while the story is read aloud, the pauses between its sentences included, and for
  /// [tapPatience] after a sentence for a reader who is asked to tap. A story that waits, is paused or is over leaves
  /// the screen to the phone's own rule: whoever puts the phone down or falls asleep does not need the light.
  void _lightFollows(ReaderController controller) {
    Timer? patience;
    var isPatient = false;
    void follow() {
      if (!ref.mounted) return;
      if (controller.phase != ReaderPhase.waitingForTap) {
        patience?.cancel();
        patience = null;
        isPatient = false;
      } else if (patience == null) {
        isPatient = true;
        patience = Timer(tapPatience, () {
          isPatient = false;
          follow();
        });
      }
      _keepLit(controller.isRunning || isPatient);
    }

    controller.addListener(follow);
    ref.onDispose(() => patience?.cancel());
  }

  void _keepLit(bool wanted) {
    if (wanted == (_light != null)) return;
    if (wanted) {
      _light = ref.listen(litScreenProvider, (_, _) {});
    } else {
      _light?.close();
      _light = null;
    }
  }

  void _write(ProgressEvent event) => unawaited(attempt(ref.read(eventLogProvider).append(event)));
}

/// Its error is a [Failure], or something worse when the database of the phone cannot be read.
final readingProvider = AsyncNotifierProvider.autoDispose.family<ReadingNotifier, Reading, StoryToRead>(
  ReadingNotifier.new,
  retry: (_, _) => null,
);
