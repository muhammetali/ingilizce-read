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
  Future<void> play(AudioClip clip) async => sounding = clip;

  @override
  Future<void> stop() async => sounding = null;

  @override
  Future<void> dispose() async => disposed = true;
}

/// A clock that moves only when a test moves it.
class FakeAudioEngine implements AudioEngine {
  Duration at = Duration.zero;
  bool playing = false;
  double speed = 1;
  bool failToLoad = false;

  /// When set, loading does not finish until the test completes it.
  Completer<void>? loadGate;

  /// When set, a jump does not arrive until the test completes it.
  Completer<void>? seekGate;
  AudioLocation? loaded;
  bool disposed = false;
  final _completed = StreamController<void>.broadcast(sync: true);
  final _interrupted = StreamController<void>.broadcast(sync: true);

  void complete() => _completed.add(null);
  void interrupt() => _interrupted.add(null);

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
  Future<void> play() async => playing = true;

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
  Future<void> dispose() async => disposed = true;
}
