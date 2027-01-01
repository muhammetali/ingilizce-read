import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader/reader.dart';

import 'support.dart';

void main() {
  late FakeAudioEngine engine;
  late FakeClipPlayer words;
  late ReaderController controller;
  late List<int> finished;
  late int completions;

  void build({PauseMode pauseMode = PauseMode.oneSecond, Duration lead = Duration.zero}) {
    engine = FakeAudioEngine();
    words = FakeClipPlayer();
    finished = [];
    completions = 0;
    controller = ReaderController(
      engine: engine,
      words: words,
      pauseMode: pauseMode,
      highlightLead: lead,
      onSentenceFinished: finished.add,
      onCompleted: () => completions++,
    );
  }

  /// Runs [body] with a controller that has loaded the story and fake timers.
  void run(
    void Function(FakeAsync async) body, {
    PauseMode pauseMode = PauseMode.oneSecond,
    Duration lead = Duration.zero,
  }) {
    fakeAsync((async) {
      build(pauseMode: pauseMode, lead: lead);
      controller.load(sampleStory(), const AssetAudio('story.m4a'), words: const AssetAudio('words.m4a'));
      async.flushMicrotasks();
      body(async);
      controller.dispose();
    });
  }

  void tickAt(FakeAsync async, int ms) {
    engine.at = Duration(milliseconds: ms);
    controller.tick();
    async.flushMicrotasks();
  }

  void start(FakeAsync async) {
    controller.play();
    async.flushMicrotasks();
  }

  test('loading leaves the reader paused on the first sentence', () {
    run((async) {
      expect(controller.phase, ReaderPhase.paused);
      expect(controller.activeSentence.value, 0);
      expect(controller.activeToken.value, isNull);
      expect(engine.playing, isFalse);
    });
  });

  test('a file that cannot be opened gives the error phase', () {
    fakeAsync((async) {
      build();
      engine.failToLoad = true;
      controller.load(sampleStory(), const AssetAudio('story.m4a'), words: const AssetAudio('words.m4a'));
      async.flushMicrotasks();
      expect(controller.phase, ReaderPhase.error);
      controller.play();
      async.flushMicrotasks();
      expect(engine.playing, isFalse);
      controller.dispose();
    });
  });

  test('play pressed while the audio is still loading starts it once loaded', () {
    fakeAsync((async) {
      build();
      engine.loadGate = Completer<void>();
      controller.load(sampleStory(), const AssetAudio('story.m4a'), words: const AssetAudio('words.m4a'));
      async.flushMicrotasks();
      controller.toggle();
      async.flushMicrotasks();
      expect(controller.phase, ReaderPhase.loading);
      expect(controller.isRunning, isTrue, reason: 'the button shows that play was heard');

      engine.loadGate!.complete();
      async.flushMicrotasks();
      expect(controller.phase, ReaderPhase.playing);
      expect(engine.playing, isTrue);
      controller.dispose();
    });
  });

  test('a second press while loading takes the request back', () {
    fakeAsync((async) {
      build();
      engine.loadGate = Completer<void>();
      controller.load(sampleStory(), const AssetAudio('story.m4a'), words: const AssetAudio('words.m4a'));
      controller.toggle();
      controller.toggle();
      async.flushMicrotasks();
      engine.loadGate!.complete();
      async.flushMicrotasks();
      expect(controller.phase, ReaderPhase.paused);
      expect(engine.playing, isFalse);
      controller.dispose();
    });
  });

  test('the marker follows the position of the player', () {
    run((async) {
      start(async);
      expect(controller.phase, ReaderPhase.playing);
      tickAt(async, 250);
      expect(controller.activeToken.value, const TokenRef(0, 0));
      tickAt(async, 700);
      expect(controller.activeToken.value, const TokenRef(0, 1));
    });
  });

  test('the marker runs ahead of the sound by the lead', () {
    run(lead: const Duration(milliseconds: 100), (async) {
      start(async);
      tickAt(async, 520);
      expect(controller.activeToken.value, const TokenRef(0, 1));
    });
  });

  test('a changed lead moves the marker from the next frame on', () {
    run((async) {
      start(async);
      tickAt(async, 520);
      expect(controller.activeToken.value, const TokenRef(0, 0));
      controller.highlightLead = const Duration(milliseconds: 120);
      tickAt(async, 521);
      expect(controller.activeToken.value, const TokenRef(0, 1));
    });
  });

  test('after a sentence it waits and then goes on to the next', () {
    run((async) {
      start(async);
      tickAt(async, 1059);
      expect(finished, isEmpty);
      tickAt(async, 1060);
      expect(finished, [0]);
      expect(controller.phase, ReaderPhase.waitingBetweenSentences);
      expect(engine.playing, isFalse);
      expect(controller.finishedSentences, 1);

      async.elapse(const Duration(milliseconds: 999));
      expect(engine.playing, isFalse);
      async.elapse(const Duration(milliseconds: 1));
      expect(controller.phase, ReaderPhase.playing);
      expect(engine.playing, isTrue);
      expect(engine.at, const Duration(milliseconds: 1260));
      expect(controller.activeSentence.value, 1);
    });
  });

  test('in tap mode it waits for the reader', () {
    run(pauseMode: PauseMode.tap, (async) {
      start(async);
      tickAt(async, 1060);
      expect(controller.phase, ReaderPhase.waitingForTap);
      async.elapse(const Duration(minutes: 1));
      expect(engine.playing, isFalse);
      start(async);
      expect(controller.activeSentence.value, 1);
      expect(engine.playing, isTrue);
    });
  });

  test('without pauses the player is never stopped', () {
    run(pauseMode: PauseMode.none, (async) {
      start(async);
      tickAt(async, 1060);
      expect(finished, [0]);
      expect(engine.playing, isTrue);
      expect(controller.activeSentence.value, 0);
      tickAt(async, 1300);
      expect(controller.activeSentence.value, 1);
      expect(controller.activeToken.value, const TokenRef(1, 0));
      tickAt(async, 2160);
      expect(finished, [0, 1]);
    });
  });

  test('turning pauses on while playing does not strand the reader', () {
    run(pauseMode: PauseMode.none, (async) {
      start(async);
      tickAt(async, 1100);
      controller.setPauseMode(PauseMode.oneSecond);
      tickAt(async, 1400);
      expect(controller.activeSentence.value, 1);
      tickAt(async, 2160);
      expect(controller.phase, ReaderPhase.waitingBetweenSentences);
      expect(finished, [0, 1]);
    });
  });

  test('pausing while it waits cancels the wait and play takes the next sentence', () {
    run((async) {
      start(async);
      tickAt(async, 1060);
      controller.pause();
      async.elapse(const Duration(seconds: 5));
      expect(controller.phase, ReaderPhase.paused);
      expect(engine.playing, isFalse);
      start(async);
      expect(controller.activeSentence.value, 1);
    });
  });

  test('pause and play resume inside the sentence', () {
    run((async) {
      start(async);
      tickAt(async, 500);
      controller.pause();
      async.flushMicrotasks();
      start(async);
      expect(engine.at, const Duration(milliseconds: 500));
    });
  });

  test('next jumps forward and keeps playing', () {
    run((async) {
      start(async);
      controller.nextSentence();
      async.flushMicrotasks();
      expect(controller.activeSentence.value, 1);
      expect(engine.playing, isTrue);
      expect(engine.at, const Duration(milliseconds: 1260));
    });
  });

  test('next while paused stays paused, and stops at the last sentence', () {
    run((async) {
      controller.nextSentence();
      controller.nextSentence();
      controller.nextSentence();
      async.flushMicrotasks();
      expect(controller.activeSentence.value, 2);
      expect(engine.playing, isFalse);
    });
  });

  test('previous restarts the sentence, or goes back near its start', () {
    run((async) {
      start(async);
      controller.playFromSentence(1);
      async.flushMicrotasks();
      tickAt(async, 1900);
      controller.previousSentence();
      async.flushMicrotasks();
      expect(controller.activeSentence.value, 1);
      expect(engine.at, const Duration(milliseconds: 1260));

      tickAt(async, 1600);
      controller.previousSentence();
      async.flushMicrotasks();
      expect(controller.activeSentence.value, 0);
    });
  });

  test('the story completes once after the last sentence', () {
    run((async) {
      controller.playFromSentence(2);
      async.flushMicrotasks();
      tickAt(async, 3260);
      expect(controller.phase, ReaderPhase.finished);
      expect(completions, 1);
      expect(controller.finishedSentences, 3);
      engine.complete();
      async.flushMicrotasks();
      expect(completions, 1);
      start(async);
      expect(controller.activeSentence.value, 0);
      expect(engine.playing, isTrue);
    });
  });

  test('the end of the file completes the story if the position check missed it', () {
    run((async) {
      controller.playFromSentence(2);
      async.flushMicrotasks();
      engine.complete();
      async.flushMicrotasks();
      expect(controller.phase, ReaderPhase.finished);
      expect(finished, [2]);
      expect(completions, 1);
    });
  });

  test('one sentence can be played alone, slower', () {
    run((async) {
      controller.playSentenceOnce(1, speed: 0.75);
      async.flushMicrotasks();
      expect(engine.speed, 0.75);
      expect(engine.at, const Duration(milliseconds: 1260));
      tickAt(async, 1800);
      expect(controller.activeToken.value, const TokenRef(1, 1));
      tickAt(async, 2100);
      expect(controller.phase, ReaderPhase.paused);
      expect(engine.playing, isFalse);
      expect(engine.speed, 1);
      expect(finished, isEmpty);
      start(async);
      expect(engine.at, const Duration(milliseconds: 1260));
    });
  });

  group('one word', () {
    const word = AudioClip(from: Duration(seconds: 2), to: Duration(milliseconds: 2700));

    void speak(FakeAsync async) {
      controller.playToken(const TokenRef(1, 0));
      async.flushMicrotasks();
    }

    test('sounds from its own recording, not from a cut of the story', () {
      run((async) {
        final before = engine.at;
        speak(async);
        expect(words.loaded!.path, 'words.m4a');
        expect(words.sounding, word);
        expect(engine.playing, isFalse);
        expect(engine.at, before);
        expect(controller.phase, ReaderPhase.paused);
      });
    });

    test('stops the story first', () {
      run((async) {
        start(async);
        speak(async);
        expect(engine.playing, isFalse);
        expect(controller.phase, ReaderPhase.paused);
        expect(words.sounding, word);
      });
    });

    test('never sounds over the story', () {
      run((async) {
        for (final begin in <Future<void> Function()>[
          controller.play,
          () => controller.playFromSentence(0),
          () => controller.playSentenceOnce(1),
          controller.nextSentence,
        ]) {
          controller.pause();
          speak(async);
          expect(words.sounding, word);
          unawaited(begin());
          async.flushMicrotasks();
          expect(words.sounding, isNull);
        }
      });
    });

    test('stops when the reader is paused, as when the app is left', () {
      run((async) {
        speak(async);
        controller.pause();
        async.flushMicrotasks();
        expect(words.sounding, isNull);
      });
    });

    test('waits for the recordings of the voice that was chosen last', () {
      run((async) {
        words.gates['first.m4a'] = Completer<void>();
        words.gates['second.m4a'] = Completer<void>();
        for (final file in ['first.m4a', 'second.m4a']) {
          controller.load(sampleStory(), const AssetAudio('story.m4a'), words: AssetAudio(file));
          async.flushMicrotasks();
        }
        words.gates['first.m4a']!.complete();
        async.flushMicrotasks();
        speak(async);
        expect(words.sounding, isNull, reason: 'the second file is not there yet');
        words.gates['second.m4a']!.complete();
        async.flushMicrotasks();
        speak(async);
        expect(words.sounding, word);
      });
    });

    test('says whether it was heard', () {
      run((async) {
        final heard = <bool>[];
        void speakAndNote() {
          unawaited(controller.playToken(const TokenRef(1, 0)).then(heard.add));
          async.flushMicrotasks();
        }

        speakAndNote();
        // During a call the device does not let the app be heard.
        words.refuses = true;
        speakAndNote();
        words.refuses = false;
        // The recording itself is broken.
        words.failToPlay = true;
        speakAndNote();
        expect(heard, [true, false, false]);
      });
    });

    test('is not heard while its recordings are not there, and says so', () {
      fakeAsync((async) {
        build();
        words.failToLoad = true;
        controller.load(sampleStory(), const AssetAudio('story.m4a'), words: const AssetAudio('words.m4a'));
        async.flushMicrotasks();
        bool? heard;
        unawaited(controller.playToken(const TokenRef(1, 0)).then((value) => heard = value));
        async.flushMicrotasks();
        expect(heard, isFalse);
        expect(words.sounding, isNull);
        controller.dispose();
      });
    });

    test('a story whose word recordings are broken can still be read', () {
      fakeAsync((async) {
        build();
        words.failToLoad = true;
        controller.load(sampleStory(), const AssetAudio('story.m4a'), words: const AssetAudio('words.m4a'));
        async.flushMicrotasks();
        expect(controller.phase, ReaderPhase.paused);
        speak(async);
        expect(words.sounding, isNull);
        start(async);
        expect(engine.playing, isTrue);
        controller.dispose();
        expect(words.disposed, isTrue);
      });
    });
  });

  group('a device that does not let the story be heard', () {
    test('leaves the reader paused, which is said until the story is heard', () {
      run((async) {
        var told = 0;
        controller.addListener(() => told++);
        engine.refuses = true;
        start(async);
        expect(engine.playing, isFalse);
        expect((controller.phase, controller.isRunning), (ReaderPhase.paused, false));
        expect(controller.soundRefused, isTrue);
        expect(told, greaterThan(0));
        engine.refuses = false;
        start(async);
        expect((controller.phase, engine.playing), (ReaderPhase.playing, true));
        expect(controller.soundRefused, isFalse);
      });
    });

    test('does so after a jump as well, and the next press plays the sentence that was chosen', () {
      run((async) {
        engine.refuses = true;
        controller.playFromSentence(1);
        async.flushMicrotasks();
        expect((controller.phase, controller.soundRefused), (ReaderPhase.paused, true));
        expect(controller.currentSentence, 1);
        engine.refuses = false;
        start(async);
        expect(engine.playing, isTrue);
        tickAt(async, 1350);
        expect(controller.activeToken.value, const TokenRef(1, 0));
      });
    });

    test('ends a sentence that was to be heard alone, and its speed with it', () {
      run((async) {
        engine.refuses = true;
        controller.playSentenceOnce(1, speed: 0.75);
        async.flushMicrotasks();
        expect((controller.phase, controller.soundRefused), (ReaderPhase.paused, true));
        expect(engine.speed, 1);
        // The story goes on as a story: it does not stop after this sentence.
        engine.refuses = false;
        start(async);
        tickAt(async, 2160);
        expect(controller.phase, ReaderPhase.waitingBetweenSentences);
      });
    });

    test('says nothing to a reader who has paused before the device answered', () {
      run((async) {
        engine
          ..refuses = true
          ..playGate = Completer<void>();
        start(async);
        expect(controller.phase, ReaderPhase.playing);
        controller.pause();
        async.flushMicrotasks();
        engine.playGate!.complete();
        async.flushMicrotasks();
        expect((controller.phase, controller.soundRefused), (ReaderPhase.paused, false));
      });
    });
  });

  group('sound that breaks', () {
    test('while it is played gives the error phase', () {
      run((async) {
        start(async);
        engine.fail();
        async.flushMicrotasks();
        expect((controller.phase, controller.isRunning), (ReaderPhase.error, false));
        expect(engine.playing, isFalse);
        // Nothing can be played until the file is opened anew.
        start(async);
        expect(engine.playing, isFalse);
      });
    });

    test('at the moment it is to be played gives the error phase as well', () {
      run((async) {
        engine.failToPlay = true;
        start(async);
        expect((controller.phase, controller.isRunning), (ReaderPhase.error, false));
        expect(engine.playing, isFalse);
      });
    });

    test('while nothing is played is left to whoever opens the file', () {
      run((async) {
        engine.fail();
        async.flushMicrotasks();
        expect(controller.phase, ReaderPhase.paused);
      });
    });
  });

  test('an interruption pauses and nothing resumes by itself', () {
    run((async) {
      start(async);
      engine.interrupt();
      async.flushMicrotasks();
      expect(controller.phase, ReaderPhase.paused);
      expect(engine.playing, isFalse);
      async.elapse(const Duration(seconds: 10));
      expect(engine.playing, isFalse);
    });
  });

  test('a chosen speed is applied to the player', () {
    run((async) {
      controller.setSpeed(0.85);
      async.flushMicrotasks();
      expect(engine.speed, 0.85);
    });
  });

  test('another narration continues from the same sentence', () {
    run((async) {
      start(async);
      controller.load(
        sampleStory(),
        const AssetAudio('other.m4a'),
        words: const AssetAudio('words.m4a'),
        startSentence: 1,
        autoPlay: true,
      );
      async.flushMicrotasks();
      expect(engine.loaded!.path, 'other.m4a');
      expect(controller.activeSentence.value, 1);
      expect(controller.finishedSentences, 1);
      expect(engine.playing, isTrue);
    });
  });

  test('play pressed before a jump has arrived does not finish the new sentence', () {
    run((async) {
      engine.at = const Duration(milliseconds: 3100);
      engine.seekGate = Completer<void>();
      controller.seekToSentence(1);
      controller.play();
      async.flushMicrotasks();
      controller.tick();
      expect(finished, isEmpty, reason: 'the old position belongs to another sentence');

      engine.seekGate!.complete();
      async.flushMicrotasks();
      expect(engine.playing, isTrue);
      tickAt(async, 1300);
      expect(controller.activeToken.value, const TokenRef(1, 0));
    });
  });

  test('pause and play during a jump still arrive at the new sentence', () {
    run((async) {
      start(async);
      engine.at = const Duration(milliseconds: 1000);
      engine.seekGate = Completer<void>();
      controller.seekToSentence(0);
      controller.pause();
      controller.play();
      async.flushMicrotasks();
      engine.at = const Duration(milliseconds: 1100);
      controller.tick();
      expect(finished, isEmpty);

      engine.seekGate!.complete();
      async.flushMicrotasks();
      expect(engine.playing, isTrue);
      expect(controller.currentSentence, 0);
    });
  });

  test('previous pressed twice quickly goes back a sentence', () {
    run((async) {
      controller.playFromSentence(1);
      async.flushMicrotasks();
      tickAt(async, 1900);
      engine.seekGate = Completer<void>();
      controller.previousSentence();
      controller.previousSentence();
      async.flushMicrotasks();
      expect(controller.currentSentence, 0);
      engine.seekGate!.complete();
      async.flushMicrotasks();
    });
  });

  test('closing the reader while the audio loads stops everything', () {
    fakeAsync((async) {
      build();
      engine.loadGate = Completer<void>();
      controller.load(
        sampleStory(),
        const AssetAudio('story.m4a'),
        words: const AssetAudio('words.m4a'),
        autoPlay: true,
      );
      async.flushMicrotasks();
      controller.dispose();
      engine.loadGate!.complete();
      async.flushMicrotasks();
      expect(engine.playing, isFalse);
    });
  });

  test('closing the reader during a jump does not start the audio', () {
    fakeAsync((async) {
      build();
      controller.load(sampleStory(), const AssetAudio('story.m4a'), words: const AssetAudio('words.m4a'));
      async.flushMicrotasks();
      engine.seekGate = Completer<void>();
      controller.playFromSentence(1);
      controller.dispose();
      engine.seekGate!.complete();
      async.flushMicrotasks();
      expect(engine.playing, isFalse);
    });
  });

  test('closing the reader right after a speed change is safe', () {
    fakeAsync((async) {
      build();
      controller.load(sampleStory(), const AssetAudio('story.m4a'), words: const AssetAudio('words.m4a'));
      async.flushMicrotasks();
      controller.setSpeed(0.75);
      controller.dispose();
      async.flushMicrotasks();
      expect(engine.speed, 0.75);
    });
  });

  test('another narration keeps the progress of a reader who went back', () {
    run((async) {
      controller.load(
        sampleStory(),
        const AssetAudio('other.m4a'),
        words: const AssetAudio('words.m4a'),
        startSentence: 0,
        finishedSentences: 2,
      );
      async.flushMicrotasks();
      expect(controller.currentSentence, 0);
      expect(controller.finishedSentences, 2);
    });
  });
}
