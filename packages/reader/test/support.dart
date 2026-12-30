import 'package:reader/reader.dart';

export 'package:reader/testing.dart';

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
