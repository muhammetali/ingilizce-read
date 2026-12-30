import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/remote_config.dart';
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
  });

  final OpenStory opened;
  final ReaderController controller;

  /// Whether the story is read aloud, the pauses between the sentences included.
  final ValueListenable<bool> isPlaying;

  /// How long the story has really been read.
  final ActiveTimeMeter time;

  /// Whether the reader has never opened a story before.
  final bool isFirst;

  Reading _having(OpenStory opened) =>
      Reading(opened: opened, controller: controller, isPlaying: isPlaying, time: time, isFirst: isFirst);
}

/// Opens a story where it was left, keeps its sound as the reader wants it, and writes down what the reader does.
class ReadingNotifier extends AsyncNotifier<Reading> {
  ReadingNotifier(this._which);

  final StoryToRead _which;

  /// Of several wishes for another voice the last one counts.
  Object? _lastWish;
  bool _isCompleted = false;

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
          _write(SentenceFinished(_storyId, sentence: sentence, mode: ReadingMode.listen)),
      onCompleted: () => _complete(time),
    );
    final isPlaying = ValueNotifier(false);
    controller.addListener(() => isPlaying.value = controller.isRunning);
    ref
      ..onDispose(() {
        controller.dispose();
        isPlaying.dispose();
      })
      ..watch(litScreenProvider)
      ..listen(remoteConfigProvider, (_, config) => controller.highlightLead = config.highlightLead)
      ..listen(preferencesProvider.select((now) => now.pause), (_, pause) => controller.setPauseMode(pause))
      ..listen(preferencesProvider.select((now) => now.speedFor(level)), (_, speed) => controller.setSpeed(speed.rate))
      ..listen(preferencesProvider.select((now) => now.voice), (_, voice) => _changeVoice(voice));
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
    final reading = before._having(opened);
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

  /// Going back from the end and hearing it again does not finish the story a second time.
  void _complete(ActiveTimeMeter time) {
    if (_isCompleted) return;
    _isCompleted = true;
    _write(StoryCompleted(_storyId, mode: ReadingMode.listen, seconds: time.total.inSeconds));
  }

  void _write(ProgressEvent event) => unawaited(ref.read(eventLogProvider).append(event));
}

/// Its error is a [Failure], or something worse when the database of the phone cannot be read.
final readingProvider = AsyncNotifierProvider.autoDispose.family<ReadingNotifier, Reading, StoryToRead>(
  ReadingNotifier.new,
  retry: (_, _) => null,
);
