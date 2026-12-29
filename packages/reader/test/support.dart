import 'dart:async';

import 'package:reader/reader.dart';

/// For tests in which no word is spoken.
const noClip = AudioClip(from: Duration.zero, to: Duration.zero);

/// Three sentences of two words each, at known times.
///
/// Sentence 0: 200–1000 ms, sentence 1: 1300–2100 ms, sentence 2: 2400–3200 ms.
ReaderStory sampleStory() {
  ReaderSentence sentence(int index, String first, String second, int at) {
    final text = '$first $second.';
    return ReaderSentence(
      index: index,
      text: text,
      translation: 'çeviri $index',
      startMs: at,
      endMs: at + 800,
      tokens: [
        ReaderToken(
          index: 0,
          start: 0,
          end: first.length,
          startMs: at,
          endMs: at + 300,
          clip: _clip(index * 2),
          lemma: first.toLowerCase(),
          pos: 'NOUN',
          gloss: 'anlam $first',
        ),
        ReaderToken(
          index: 1,
          start: first.length + 1,
          end: first.length + 1 + second.length,
          startMs: at + 400,
          endMs: at + 800,
          clip: _clip(index * 2 + 1),
          lemma: second.toLowerCase(),
          pos: 'VERB',
          gloss: 'anlam $second',
        ),
      ],
    );
  }

  return ReaderStory(
    title: 'Sample',
    supportTitle: 'Örnek',
    paragraphs: const [
      [0, 1],
      [2],
    ],
    sentences: [
      sentence(0, 'Birds', 'sing', 200),
      sentence(1, 'Dogs', 'run', 1300),
      sentence(2, 'Cats', 'sleep', 2400),
    ],
    duration: const Duration(milliseconds: 3600),
  );
}

/// The recordings of single words lie one second apart.
AudioClip _clip(int position) => AudioClip(
  from: Duration(seconds: position),
  to: Duration(milliseconds: position * 1000 + 700),
);

/// Remembers which recording of a word is sounding.
class FakeClipPlayer implements ClipPlayer {
  AudioLocation? loaded;
  AudioClip? sounding;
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
  Future<void> dispose() async {}
}
