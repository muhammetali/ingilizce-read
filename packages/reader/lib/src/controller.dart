import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:reader/src/audio_engine.dart';
import 'package:reader/src/locate.dart';
import 'package:reader/src/models.dart';

enum ReaderPhase { idle, loading, playing, paused, waitingBetweenSentences, waitingForTap, finished, error }

/// What happens when a sentence ends.
enum PauseMode {
  none(Duration.zero),
  oneSecond(Duration(seconds: 1)),
  twoSeconds(Duration(seconds: 2)),
  tap(null);

  const PauseMode(this.wait);
  final Duration? wait;
}

/// Drives the audio engine and says which sentence and word are being read.
///
/// The owner calls [tick] on every frame while [phase] is playing. The ticks
/// only decide how often the engine's position is read; they are not a clock.
class ReaderController extends ChangeNotifier {
  ReaderController({
    required this._engine,
    required this._words,
    this.highlightLead = Duration.zero,
    this._pauseMode = PauseMode.oneSecond,
    this._speed = 1,
    this.onSentenceFinished,
    this.onCompleted,
  }) {
    _subscriptions
      ..add(_engine.completed.listen((_) => _onAudioEnd()))
      ..add(_engine.interrupted.listen((_) => unawaited(pause())))
      ..add(_engine.failed.listen((_) => _onAudioFailed()));
  }

  /// "Previous" within this much of a sentence's start goes one further back.
  static const _restartWindowMs = 500;

  final AudioEngine _engine;
  final ClipPlayer _words;

  /// How far the marker runs ahead of the sound.
  Duration highlightLead;
  final ValueChanged<int>? onSentenceFinished;
  final VoidCallback? onCompleted;

  final activeSentence = ValueNotifier<int?>(null);
  final activeToken = ValueNotifier<TokenRef?>(null);

  final _subscriptions = <StreamSubscription<void>>[];
  ReaderStory? _story;
  ReaderPhase _phase = ReaderPhase.idle;
  PauseMode _pauseMode;
  double _speed;
  int _finished = 0;

  int _current = 0;
  bool _announced = false;
  int? _pendingNext;
  int? _stopAtMs;
  bool _wordsLoaded = false;
  int _wordLoads = 0;
  bool _otherSpeed = false;
  bool _restartCurrent = false;
  bool _seeking = false;
  bool _playWhenLoaded = false;
  bool _soundRefused = false;
  int _generation = 0;
  Timer? _wait;
  bool _disposed = false;

  ReaderStory? get story => _story;
  ReaderPhase get phase => _phase;
  PauseMode get pauseMode => _pauseMode;
  double get speed => _speed;
  int get finishedSentences => _finished;

  /// The sentence the next command works from.
  int get currentSentence => _current;

  /// True while the story is moving forward, including between sentences and
  /// while it is about to start because play was pressed during loading.
  bool get isRunning =>
      _phase == ReaderPhase.playing ||
      _phase == ReaderPhase.waitingBetweenSentences ||
      (_phase == ReaderPhase.loading && _playWhenLoaded);

  /// True after the device did not let the story be heard, as during a call, until the story is heard again. The reader
  /// is paused then, and has to be told why.
  bool get soundRefused => _soundRefused;

  bool get _ready =>
      _story != null && _phase != ReaderPhase.idle && _phase != ReaderPhase.loading && _phase != ReaderPhase.error;

  int get _count => _story!.sentences.length;

  /// [finishedSentences] keeps the progress when the reader is somewhere before it.
  Future<void> load(
    ReaderStory story,
    AudioLocation audio, {
    required AudioLocation words,
    int startSentence = 0,
    int finishedSentences = 0,
    bool autoPlay = false,
  }) async {
    final generation = ++_generation;
    _reset();
    _playWhenLoaded = autoPlay;
    _story = story;
    _current = startSentence.clamp(0, story.sentences.length - 1);
    _finished = finishedSentences > _current ? finishedSentences : _current;
    activeSentence.value = _current;
    activeToken.value = null;
    _setPhase(ReaderPhase.loading);
    unawaited(_loadWords(words));
    try {
      await _engine.load(audio);
      await _engine.setSpeed(_speed);
      if (generation != _generation) return;
      await _engine.seek(_current == 0 ? Duration.zero : _startOf(_current));
    } on Object catch (error, stack) {
      if (generation != _generation) return;
      debugPrint('reader: audio failed to load: $error\n$stack');
      _setPhase(ReaderPhase.error);
      return;
    }
    if (generation != _generation) return;
    _setPhase(ReaderPhase.paused);
    if (_playWhenLoaded) await playFromSentence(_current);
  }

  /// The story can be read without them, so a failure here only silences words.
  Future<void> _loadWords(AudioLocation location) async {
    _wordsLoaded = false;
    final load = ++_wordLoads;
    try {
      await _words.stop();
      await _words.load(location);
      // Another voice may have been chosen meanwhile.
      if (load == _wordLoads) _wordsLoaded = true;
    } on Object catch (error, stack) {
      debugPrint('reader: word recordings failed to load: $error\n$stack');
    }
  }

  Future<void> play() async {
    // The first load takes a moment; a press during it must not be lost.
    if (_phase == ReaderPhase.loading) return _requestPlay(true);
    if (!_ready || _phase == ReaderPhase.playing) return;
    unawaited(_words.stop());
    _wait?.cancel();
    final next = _phase == ReaderPhase.finished ? 0 : _pendingNext;
    if (next != null) return playFromSentence(next);
    if (_restartCurrent) return playFromSentence(_current);
    _setPhase(ReaderPhase.playing);
    await _sound();
  }

  Future<void> pause() async {
    unawaited(_words.stop());
    if (_phase == ReaderPhase.loading) return _requestPlay(false);
    if (!_ready || _phase == ReaderPhase.paused || _phase == ReaderPhase.finished) return;
    _generation++;
    // The jump may still be on its way; play must not trust the position then.
    if (_seeking) _restartCurrent = true;
    _seeking = false;
    _wait?.cancel();
    if (_stopAtMs != null) _leaveOnce();
    _setPhase(ReaderPhase.paused);
    await _engine.pause();
  }

  Future<void> toggle() => isRunning ? pause() : play();

  /// Jumps to a sentence and plays it.
  Future<void> playFromSentence(int index) async {
    if (_phase == ReaderPhase.loading) {
      _current = index;
      return _requestPlay(true);
    }
    if (!_ready) return;
    _moveTo(index);
    _setPhase(ReaderPhase.playing);
    await _seekThenPlay(_startOf(index));
  }

  /// Jumps to a sentence, keeping the reader playing or paused.
  Future<void> seekToSentence(int index) async {
    if (!_ready) return;
    if (isRunning || _phase == ReaderPhase.waitingForTap) return playFromSentence(index);
    _generation++;
    _moveTo(index);
    // Play may be pressed before this jump arrives, so it jumps again.
    _restartCurrent = true;
    _setPhase(ReaderPhase.paused);
    await _engine.seek(_startOf(index));
  }

  Future<void> nextSentence() async {
    if (!_ready || _current + 1 >= _count) return;
    await seekToSentence(_current + 1);
  }

  Future<void> previousSentence() async {
    if (!_ready) return;
    // During a jump the position is still that of the place left behind.
    final sinceStart = _seeking ? 0 : _engine.position.inMilliseconds - _story!.sentences[_current].startMs;
    final back = _pendingNext == null && sinceStart < _restartWindowMs && _current > 0;
    await seekToSentence(back ? _current - 1 : _current);
  }

  /// Plays one sentence and stops, optionally at another speed.
  Future<void> playSentenceOnce(int index, {double? speed}) async {
    if (!_ready) return;
    _moveTo(index);
    _stopAtMs = _story!.sentences[index].endMs;
    await _playOnce(_startOf(index), speed: speed);
  }

  /// Stops the story and plays the recording of one word. False when the word is not heard: its recordings could not
  /// be opened or are not there yet, or the device does not let the app be heard now.
  Future<bool> playToken(TokenRef ref) async {
    if (!_ready) return false;
    await pause();
    if (!_wordsLoaded) return false;
    try {
      return await _words.play(_story!.sentences[ref.sentence].tokens[ref.token].clip);
    } on Object catch (error, stack) {
      debugPrint('reader: a word could not be played: $error\n$stack');
      return false;
    }
  }

  Future<void> setSpeed(double speed) async {
    _speed = speed;
    notifyListeners();
    if (!_otherSpeed) await _engine.setSpeed(speed);
  }

  void setPauseMode(PauseMode mode) {
    _pauseMode = mode;
    if (_phase == ReaderPhase.waitingBetweenSentences) {
      _wait?.cancel();
      if (mode == PauseMode.tap) {
        _setPhase(ReaderPhase.waitingForTap);
      } else if (mode == PauseMode.none) {
        unawaited(play());
      } else {
        _wait = Timer(mode.wait!, () => unawaited(play()));
      }
    }
    notifyListeners();
  }

  /// Reads the engine's position and moves the marker.
  void tick() {
    if (_phase != ReaderPhase.playing || _seeking) return;
    final position = _engine.position.inMilliseconds;
    final stopAt = _stopAtMs;
    if (stopAt != null) {
      _mark(position, within: _current);
      if (position >= stopAt) _endOnce();
      return;
    }
    final sentences = _story!.sentences;
    // Playing on past a finished sentence: there is no pause, or it was turned
    // on after that sentence had already ended.
    if (_announced && _current + 1 < _count) {
      if (position + highlightLead.inMilliseconds >= sentences[_current + 1].startMs) {
        _current++;
        _announced = false;
      }
    }
    _mark(position, within: _current);
    if (!_announced && position >= _story!.clipOf(_current).to.inMilliseconds) _finishSentence();
  }

  @override
  void dispose() {
    _disposed = true;
    // Whatever is still loading or jumping must not go on.
    _generation++;
    _wait?.cancel();
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    unawaited(_engine.dispose());
    unawaited(_words.dispose());
    activeSentence.dispose();
    activeToken.dispose();
    super.dispose();
  }

  void _requestPlay(bool wanted) {
    _playWhenLoaded = wanted;
    notifyListeners();
  }

  void _mark(int position, {required int within}) {
    final sentence = _story!.sentences[within];
    final token = tokenAt(sentence, position + highlightLead.inMilliseconds);
    activeSentence.value = within;
    activeToken.value = token == null ? null : TokenRef(within, token);
  }

  void _finishSentence() {
    _announced = true;
    if (_current + 1 > _finished) _finished = _current + 1;
    onSentenceFinished?.call(_current);
    if (_current + 1 >= _count) return _complete();
    final mode = _pauseMode;
    if (mode != PauseMode.none) {
      _pendingNext = _current + 1;
      unawaited(_engine.pause());
      final wait = mode.wait;
      if (wait == null) {
        _setPhase(ReaderPhase.waitingForTap);
        return;
      }
      _setPhase(ReaderPhase.waitingBetweenSentences);
      _wait = Timer(wait, () => unawaited(play()));
      return;
    }
    notifyListeners();
  }

  void _complete() {
    _generation++;
    _finished = _count;
    _setPhase(ReaderPhase.finished);
    unawaited(_engine.pause());
    onCompleted?.call();
  }

  /// The file cannot be played any further. Whoever opens a file hears about that from the opening itself.
  void _onAudioFailed() {
    if (_phase != ReaderPhase.playing) return;
    _generation++;
    _seeking = false;
    if (_stopAtMs != null) _leaveOnce();
    _setPhase(ReaderPhase.error);
    unawaited(_engine.pause());
  }

  /// The file ended before the position check caught the last sentence.
  void _onAudioEnd() {
    if (_phase != ReaderPhase.playing || _seeking) return;
    if (_stopAtMs != null) return _endOnce();
    _current = _count - 1;
    if (!_announced) onSentenceFinished?.call(_current);
    _announced = true;
    _complete();
  }

  Future<void> _playOnce(Duration from, {double? speed}) async {
    _setPhase(ReaderPhase.playing);
    if (speed != null && speed != _speed) {
      _otherSpeed = true;
      unawaited(_engine.setSpeed(speed));
    }
    await _seekThenPlay(from);
  }

  void _endOnce() {
    _leaveOnce();
    _setPhase(ReaderPhase.paused);
    unawaited(_engine.pause());
  }

  void _leaveOnce() {
    _stopAtMs = null;
    _restartCurrent = true;
    if (_otherSpeed) {
      _otherSpeed = false;
      unawaited(_engine.setSpeed(_speed));
    }
  }

  /// Makes [index] the current sentence and forgets anything in progress.
  void _moveTo(int index) {
    unawaited(_words.stop());
    _wait?.cancel();
    if (_stopAtMs != null) _leaveOnce();
    _current = index;
    _announced = false;
    _pendingNext = null;
    _restartCurrent = false;
    activeSentence.value = index;
    activeToken.value = null;
  }

  Duration _startOf(int index) => _story!.clipOf(index).from;

  Future<void> _seekThenPlay(Duration position) async {
    final generation = ++_generation;
    // The position is stale until the seek is done.
    _seeking = true;
    await _engine.seek(position);
    if (generation != _generation) return;
    _seeking = false;
    await _sound();
  }

  /// Asks the engine for sound. A reader whom the device does not let be heard is paused again and told so: a story
  /// that seems to play without sound would leave its reader waiting.
  Future<void> _sound() async {
    final generation = _generation;
    final bool isHeard;
    try {
      isHeard = await _engine.play();
    } on Object catch (error, stack) {
      debugPrint('reader: audio failed to play: $error\n$stack');
      if (!_disposed && generation == _generation) _onAudioFailed();
      return;
    }
    if (_disposed) return;
    if (isHeard) {
      if (_soundRefused) {
        _soundRefused = false;
        notifyListeners();
      }
      return;
    }
    // What the reader has done meanwhile stands.
    if (generation != _generation || _phase != ReaderPhase.playing) return;
    _soundRefused = true;
    await pause();
  }

  void _reset() {
    _wait?.cancel();
    _current = 0;
    _announced = false;
    _pendingNext = null;
    _stopAtMs = null;
    _otherSpeed = false;
    _restartCurrent = false;
    _seeking = false;
    _soundRefused = false;
    _finished = 0;
  }

  void _setPhase(ReaderPhase phase) {
    _phase = phase;
    if (!_disposed) notifyListeners();
  }
}
