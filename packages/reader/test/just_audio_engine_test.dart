import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader/reader.dart';

class _Session implements AudioSession {
  final configured = Completer<void>();
  final interruptions = StreamController<AudioInterruptionEvent>.broadcast(sync: true);
  final noisy = StreamController<void>.broadcast(sync: true);

  /// What the device answers to a wish to be heard: yes, no as Android says it, or an error as iOS says it.
  bool? grants = true;

  /// When set, the device takes this long to answer a wish to be heard.
  Future<void>? answer;

  /// What was asked of the session, in order: to be active or not, and with which word to the other apps.
  final asked = <(bool, AVAudioSessionSetActiveOptions?)>[];

  @override
  Future<void> configure(AudioSessionConfiguration configuration) => configured.future;

  @override
  Future<bool> setActive(
    bool active, {
    AVAudioSessionSetActiveOptions? avAudioSessionSetActiveOptions,
    AndroidAudioFocusGainType? androidAudioFocusGainType,
    AndroidAudioAttributes? androidAudioAttributes,
    bool? androidWillPauseWhenDucked,
    AudioSessionConfiguration fallbackConfiguration = const AudioSessionConfiguration.music(),
  }) async {
    asked.add((active, avAudioSessionSetActiveOptions));
    if (!active) return true;
    await answer;
    return grants ?? (throw PlatformException(code: '561017449', message: 'insufficient priority'));
  }

  @override
  Stream<AudioInterruptionEvent> get interruptionEventStream => interruptions.stream;
  @override
  Stream<void> get becomingNoisyEventStream => noisy.stream;
  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Session session;
  late JustAudioEngine engine;

  setUp(() {
    session = _Session();
    engine = JustAudioEngine(openSession: () async => session);
  });

  /// There is no audio plugin in a unit test, so opening the file fails; only the session matters here.
  void load() => runZonedGuarded(() => unawaited(engine.load(const AssetAudio('story.m4a'))), (_, _) {});

  /// Asks [play] for sound and gives back its answer. The player itself has nothing to play with in a unit test.
  Future<bool?> heard(Future<bool> Function() play) async {
    bool? answer;
    runZonedGuarded(() => unawaited(play().then((value) => answer = value)), (_, _) {});
    await pumpEventQueue();
    return answer;
  }

  const giveBack = (false, AVAudioSessionSetActiveOptions.notifyOthersOnDeactivation);

  test('a call or removed headphones interrupt the reader', () async {
    var heard = 0;
    engine.interrupted.listen((_) => heard++);
    session.configured.complete();
    load();
    await pumpEventQueue();
    session.interruptions.add(AudioInterruptionEvent(true, AudioInterruptionType.pause));
    session.interruptions.add(AudioInterruptionEvent(false, AudioInterruptionType.pause));
    session.noisy.add(null);
    await pumpEventQueue();
    expect(heard, 2, reason: 'the end of a call is not an interruption');
  });

  test('an engine closed while it is being set up does not listen to the device', () async {
    load();
    await pumpEventQueue();
    await engine.dispose();
    session.configured.complete();
    await pumpEventQueue();
    expect(session.interruptions.hasListener, isFalse);
    expect(session.noisy.hasListener, isFalse);
  });

  group('before it plays, the engine asks the device whether it may be heard', () {
    setUp(() => session.configured.complete());

    test('and says yes when the device does', () async {
      expect(await heard(engine.play), isTrue);
      expect(session.asked, [(true, null)]);
    });

    test('and says no when Android does, or when iOS refuses with an error, as during a call', () async {
      for (final answer in [false, null]) {
        session.grants = answer;
        expect(await heard(engine.play), isFalse, reason: '$answer');
      }
    });
  });

  group('the session of the device', () {
    setUp(() => session.configured.complete());

    test('is given back when the engine that was heard is closed, and the other apps are told', () async {
      await heard(engine.play);
      await engine.dispose();
      expect(session.asked, [(true, null), giveBack]);
    });

    test('is left alone by an engine that was never heard', () async {
      await engine.dispose();
      expect(session.asked, isEmpty);
      // The device said no: there is nothing to give back either.
      final refused = JustAudioEngine(openSession: () async => session);
      session.grants = false;
      await heard(refused.play);
      await refused.dispose();
      expect(session.asked, [(true, null)]);
    });

    test('stays with the app while another of its players holds it', () async {
      // The story and its words, or a story and a quiz: the device has one session for all of them.
      final other = JustAudioEngine(openSession: () async => session);
      await heard(engine.play);
      await heard(other.play);
      await engine.dispose();
      expect(session.asked, isNot(contains(giveBack)));
      await other.dispose();
      expect(session.asked.last, giveBack);
      expect(session.asked.where((wish) => wish == giveBack), hasLength(1));
    });

    test('is not taken by an engine that was closed while the device was asked', () async {
      final device = Completer<void>();
      session.answer = device.future;
      bool? answer;
      runZonedGuarded(() => unawaited(engine.play().then((value) => answer = value)), (_, _) {});
      await pumpEventQueue();
      await engine.dispose();
      device.complete();
      await pumpEventQueue();
      expect(answer, isFalse);
      expect(session.asked, [(true, null), giveBack]);
    });
  });

  test('a clip player closed while it is being set up does not listen either', () async {
    final clips = JustAudioClipPlayer(openSession: () async => session);
    runZonedGuarded(() => unawaited(clips.load(const AssetAudio('words.m4a'))), (_, _) {});
    await pumpEventQueue();
    await clips.dispose();
    session.configured.complete();
    await pumpEventQueue();
    expect(session.interruptions.hasListener, isFalse);
  });
}
