import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

import 'audio_engine.dart';

class JustAudioEngine implements AudioEngine {
  // Interruptions are handled here so the reader learns about them.
  JustAudioEngine({this.volume = 1, this._openSession = _deviceSession})
    : _player = AudioPlayer(handleInterruptions: false);

  static Future<AudioSession> _deviceSession() => AudioSession.instance;

  /// Lowered to silence by automated runs on a simulator.
  final double volume;

  final Future<AudioSession> Function() _openSession;
  final AudioPlayer _player;
  final _interrupted = StreamController<void>.broadcast();
  final _subscriptions = <StreamSubscription<Object?>>[];
  Future<void>? _session;
  bool _disposed = false;

  Future<void> _configureSession() async {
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

  @override
  Future<void> load(AudioLocation location) async {
    await (_session ??= _configureSession());
    await _player.pause();
    await _player.setVolume(volume);
    await switch (location) {
      AssetAudio(:final path) => _player.setAsset(path),
      FileAudio(:final path) => _player.setFilePath(path),
    };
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
  Stream<void> get interrupted => _interrupted.stream;

  @override
  Future<void> dispose() async {
    _disposed = true;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _interrupted.close();
    await _player.dispose();
  }
}
