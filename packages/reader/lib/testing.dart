/// Players without sound, for the tests of this package and of the app.
library;

import 'dart:async';

import 'package:reader/reader.dart';

/// Remembers which recording of a word is sounding.
class FakeClipPlayer implements ClipPlayer {
  AudioLocation? loaded;
  AudioClip? sounding;
  double speed = 1;
  bool failToLoad = false;

  /// Whether a recording that was opened cannot be played.
  bool failToPlay = false;

  /// Whether the device does not let the app be heard, as during a call.
  bool refuses = false;
  bool disposed = false;

  /// Loading a path listed here does not finish until the test completes it.
  final gates = <String, Completer<void>>{};

  @override
  Future<void> load(AudioLocation location) async {
    if (failToLoad) throw StateError('broken file');
    loaded = location;
    await gates[location.path]?.future;
  }

  @override
  Future<void> setSpeed(double speed) async => this.speed = speed;

  @override
  Future<bool> play(AudioClip clip) async {
    if (failToPlay) throw StateError('broken recording');
    if (!refuses) _hear(clip);
    return !refuses;
  }

  @override
  Future<void> stop() async => _hear(null);

  /// The clip has been played to its end.
  void end() => _hear(null);

  void _hear(AudioClip? clip) {
    sounding = clip;
    _audible.add(clip != null);
  }

  final _audible = StreamController<bool>.broadcast(sync: true);

  @override
  Stream<bool> get audible => Stream.multi((listener) {
    listener.add(sounding != null);
    final changes = _audible.stream.listen(listener.add);
    listener.onCancel = changes.cancel;
  });

  @override
  Future<void> dispose() async => disposed = true;
}

/// A clock that moves only when a test moves it.
class FakeAudioEngine implements AudioEngine {
  Duration at = Duration.zero;
  bool playing = false;
  double speed = 1;
  bool failToLoad = false;

  /// Whether the device does not let the app be heard, as during a call.
  bool refuses = false;

  /// Whether the player breaks when it is asked to play.
  bool failToPlay = false;

  /// When set, the device does not answer a wish to play until the test completes it.
  Completer<void>? playGate;

  /// When set, loading does not finish until the test completes it.
  Completer<void>? loadGate;

  /// When set, a jump does not arrive until the test completes it.
  Completer<void>? seekGate;
  AudioLocation? loaded;
  bool disposed = false;
  final _completed = StreamController<void>.broadcast(sync: true);
  final _interrupted = StreamController<void>.broadcast(sync: true);
  final _failed = StreamController<void>.broadcast(sync: true);

  void complete() => _completed.add(null);
  void interrupt() => _interrupted.add(null);

  /// The file breaks while it is played.
  void fail() => _failed.add(null);

  @override
  Future<void> load(AudioLocation location) async {
    await loadGate?.future;
    if (failToLoad) throw StateError('broken file');
    loaded = location;
    at = Duration.zero;
    playing = false;
  }

  @override
  Duration get position => at;

  @override
  Future<bool> play() async {
    await playGate?.future;
    if (failToPlay) throw StateError('broken player');
    if (!refuses) playing = true;
    return !refuses;
  }

  @override
  Future<void> pause() async => playing = false;

  @override
  Future<void> seek(Duration position) async {
    await seekGate?.future;
    at = position;
  }

  @override
  Future<void> setSpeed(double speed) async => this.speed = speed;

  @override
  Stream<void> get completed => _completed.stream;

  @override
  Stream<void> get interrupted => _interrupted.stream;

  @override
  Stream<void> get failed => _failed.stream;

  @override
  Future<void> dispose() async => disposed = true;
}
