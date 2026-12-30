import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import 'package:reader/src/audio_engine.dart';
import 'package:reader/src/models.dart';

Future<AudioSession> _deviceSession() => AudioSession.instance;

Future<void> _open(AudioPlayer player, AudioLocation location) => switch (location) {
  AssetAudio(:final path) => player.setAsset(path),
  FileAudio(:final path) => player.setFilePath(path),
};

/// The device's audio session, set up for speech, and the moments sound must stop.
class _SpeechSession {
  _SpeechSession(this._openSession);

  final Future<AudioSession> Function() _openSession;
  final _interrupted = StreamController<void>.broadcast();
  final _subscriptions = <StreamSubscription<Object?>>[];
  Future<void>? _ready;
  bool _disposed = false;

  /// A call, another app, or headphones removed.
  Stream<void> get interrupted => _interrupted.stream;

  Future<void> get ready => _ready ??= _configure();

  Future<void> _configure() async {
    final session = await _openSession();
    // Speech playback: audible with the iOS silent switch on.
    await session.configure(const AudioSessionConfiguration.speech());
    if (_disposed) return;
    _subscriptions
      ..add(
        session.interruptionEventStream.listen((event) {
          if (event.begin) _interrupted.add(null);
        }),
      )
      ..add(session.becomingNoisyEventStream.listen((_) => _interrupted.add(null)));
  }

  Future<void> dispose() async {
    _disposed = true;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _interrupted.close();
  }
}

class JustAudioEngine implements AudioEngine {
  // Interruptions are handled here so the reader learns about them.
  JustAudioEngine({this.volume = 1, Future<AudioSession> Function() openSession = _deviceSession})
    : _session = _SpeechSession(openSession),
      _player = AudioPlayer(handleInterruptions: false);

  /// Lowered to silence by automated runs on a simulator.
  final double volume;

  final _SpeechSession _session;
  final AudioPlayer _player;

  @override
  Future<void> load(AudioLocation location) async {
    await _session.ready;
    await _player.pause();
    await _player.setVolume(volume);
    await _open(_player, location);
  }

  @override
  Duration get position => _player.position;

  @override
  Future<void> play() async {
    // just_audio completes play() only when playback stops.
    unawaited(_player.play());
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  Stream<void> get completed =>
      _player.processingStateStream.where((state) => state == ProcessingState.completed).map((_) {});

  @override
  Stream<void> get interrupted => _session.interrupted;

  @override
  Future<void> dispose() async {
    await _session.dispose();
    await _player.dispose();
  }
}

class JustAudioClipPlayer implements ClipPlayer {
  JustAudioClipPlayer({this.volume = 1, Future<AudioSession> Function() openSession = _deviceSession})
    : _session = _SpeechSession(openSession),
      _player = AudioPlayer(handleInterruptions: false) {
    _session.interrupted.listen((_) => unawaited(stop()));
  }

  final double volume;
  final _SpeechSession _session;
  final AudioPlayer _player;

  /// Counts the wishes; opening a clip takes a moment, and only the last wish counts.
  int _wish = 0;

  @override
  Future<void> load(AudioLocation location) async {
    _wish++;
    await _session.ready;
    await _player.setVolume(volume);
    await _open(_player, location);
  }

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  Future<void> play(AudioClip clip) async {
    final wish = ++_wish;
    await _player.pause();
    try {
      await _player.setClip(start: clip.from, end: clip.to);
    } on PlayerInterruptedException {
      return; // another clip was asked for meanwhile
    }
    if (wish == _wish) unawaited(_player.play());
  }

  @override
  Future<void> stop() {
    _wish++;
    return _player.pause();
  }

  @override
  Future<void> dispose() async {
    _wish++;
    await _session.dispose();
    await _player.dispose();
  }

  /// Fires when a clip has been played to its end, for tests on a device.
  @visibleForTesting
  Stream<void> get ended => _player.processingStateStream
      .skip(1) // a new listener is first told the state of the clip before
      .where((state) => state == ProcessingState.completed)
      .map((_) {});
}
