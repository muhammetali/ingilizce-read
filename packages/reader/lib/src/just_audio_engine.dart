import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import 'package:reader/src/audio_engine.dart';
import 'package:reader/src/models.dart';

Future<AudioSession> _deviceSession() => AudioSession.instance;

Future<void> _open(AudioPlayer player, AudioLocation location) => switch (location) {
  AssetAudio(:final path) => player.setAsset(path),
  FileAudio(:final path) => player.setFilePath(path),
};

/// The device's audio session, set up for speech: the moments sound must stop, whether the app may be heard at all, and
/// giving the session back when the app has nothing more to say.
class _SpeechSession {
  _SpeechSession(this._openSession);

  /// How many players hold each session. The device has one for the whole app, which the story, its words and a quiz
  /// share: it is given back when the last player that was heard is closed.
  static final _holders = <AudioSession, int>{};

  final Future<AudioSession> Function() _openSession;
  final _interrupted = StreamController<void>.broadcast();
  final _subscriptions = <StreamSubscription<Object?>>[];
  Future<AudioSession>? _session;

  /// The session, once this player has been heard with it.
  AudioSession? _held;
  bool _disposed = false;

  /// A call, another app, or headphones removed.
  Stream<void> get interrupted => _interrupted.stream;

  Future<void> get ready => _configured;

  Future<AudioSession> get _configured => _session ??= _configure();

  Future<AudioSession> _configure() async {
    final session = await _openSession();
    // Speech playback: audible with the iOS silent switch on.
    await session.configure(const AudioSessionConfiguration.speech());
    if (_disposed) return session;
    _subscriptions
      ..add(
        session.interruptionEventStream.listen((event) {
          if (event.begin) _interrupted.add(null);
        }),
      )
      ..add(session.becomingNoisyEventStream.listen((_) => _interrupted.add(null)));
    return session;
  }

  /// Asks the device to let the app be heard, the way audio_session shows it to the authors of players. False when the
  /// device does not, as during a call: nothing must be played then.
  Future<bool> activate() async {
    final session = await _configured;
    if (_disposed) return false;
    final bool isGranted;
    try {
      isGranted = await session.setActive(true);
    } on PlatformException catch (error) {
      // iOS refuses with an error where Android answers no.
      debugPrint('reader: the device does not let the app be heard: $error');
      return false;
    }
    if (!isGranted) return false;
    if (_held == null) {
      _held = session;
      _holders[session] = (_holders[session] ?? 0) + 1;
    }
    // Closed while the device was asked: what was just taken goes back.
    if (_disposed) await giveBack();
    return !_disposed;
  }

  /// Stops listening to the device.
  Future<void> dispose() async {
    _disposed = true;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _interrupted.close();
  }

  /// Gives the session back once no player of the app holds it any more, and tells the other apps: music that the
  /// reader has stopped learns that it may go on. To be called when this player is silent; the device refuses while
  /// something is still playing.
  Future<void> giveBack() async {
    final session = _held;
    if (session == null) return;
    _held = null;
    final others = _holders[session]! - 1;
    if (others > 0) {
      _holders[session] = others;
      return;
    }
    _holders.remove(session);
    try {
      await session.setActive(
        false,
        avAudioSessionSetActiveOptions: AVAudioSessionSetActiveOptions.notifyOthersOnDeactivation,
      );
    } on PlatformException catch (error) {
      // Something else of the app is being heard after all; the session stays with it.
      debugPrint('reader: the audio session could not be given back: $error');
    }
  }
}

class JustAudioEngine implements AudioEngine {
  // Interruptions and the wish to be heard are handled here, so that the reader learns about them.
  JustAudioEngine({this.volume = 1, Future<AudioSession> Function() openSession = _deviceSession})
    : _session = _SpeechSession(openSession),
      _player = AudioPlayer(handleInterruptions: false, handleAudioSessionActivation: false);

  /// Lowered to silence by automated runs on a simulator.
  final double volume;

  final _SpeechSession _session;
  final AudioPlayer _player;

  /// Counts the wishes: the device takes a moment to answer, and a pause in between must win.
  int _wish = 0;

  @override
  Future<void> load(AudioLocation location) async {
    _wish++;
    await _session.ready;
    await _player.pause();
    await _player.setVolume(volume);
    await _open(_player, location);
  }

  @override
  Duration get position => _player.position;

  @override
  Future<bool> play() async {
    final wish = ++_wish;
    if (!await _session.activate()) return false;
    // just_audio completes play() only when playback stops.
    if (wish == _wish) unawaited(_player.play());
    return true;
  }

  @override
  Future<void> pause() {
    _wish++;
    return _player.pause();
  }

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
  Stream<void> get failed => _player.errorStream.map((_) {});

  @override
  Future<void> dispose() async {
    _wish++;
    await _session.dispose();
    await _player.dispose();
    await _session.giveBack();
  }
}

class JustAudioClipPlayer implements ClipPlayer {
  JustAudioClipPlayer({this.volume = 1, Future<AudioSession> Function() openSession = _deviceSession})
    : _session = _SpeechSession(openSession),
      _player = AudioPlayer(handleInterruptions: false, handleAudioSessionActivation: false) {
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
  Future<bool> play(AudioClip clip) async {
    final wish = ++_wish;
    await _player.pause();
    try {
      await _player.setClip(start: clip.from, end: clip.to);
    } on PlayerInterruptedException {
      return true; // another clip was asked for meanwhile
    }
    if (wish != _wish) return true;
    if (!await _session.activate()) return false;
    if (wish == _wish) unawaited(_player.play());
    return true;
  }

  @override
  Future<void> stop() {
    _wish++;
    return _player.pause();
  }

  /// The player goes on saying that it plays after the end of a clip.
  @override
  Stream<bool> get audible => _player.playerStateStream
      .map(
        (state) =>
            state.playing &&
            state.processingState != ProcessingState.completed &&
            state.processingState != ProcessingState.idle,
      )
      .distinct();

  @override
  Future<void> dispose() async {
    _wish++;
    await _session.dispose();
    await _player.dispose();
    await _session.giveBack();
  }

  /// Fires when a clip has been played to its end, for tests on a device.
  @visibleForTesting
  Stream<void> get ended => _player.processingStateStream
      .skip(1) // a new listener is first told the state of the clip before
      .where((state) => state == ProcessingState.completed)
      .map((_) {});
}
