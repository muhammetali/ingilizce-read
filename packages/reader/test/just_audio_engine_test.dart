import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader/reader.dart';

class _Session implements AudioSession {
  final configured = Completer<void>();
  final interruptions = StreamController<AudioInterruptionEvent>.broadcast(sync: true);
  final noisy = StreamController<void>.broadcast(sync: true);

  @override
  Future<void> configure(AudioSessionConfiguration configuration) => configured.future;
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
