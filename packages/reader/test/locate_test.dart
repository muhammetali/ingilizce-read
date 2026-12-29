import 'package:flutter_test/flutter_test.dart';
import 'package:reader/reader.dart';

import 'support.dart';

void main() {
  final sentences = sampleStory().sentences;

  void expectAt(int ms, int? sentence, int? token) {
    expect(locate(sentences, ms), (sentence: sentence, token: token), reason: '$ms ms');
  }

  test('nothing is read before the first word', () {
    expectAt(0, null, null);
    expectAt(199, null, null);
  });

  test('a word keeps the marker until the next one starts', () {
    expectAt(200, 0, 0);
    expectAt(550, 0, 0);
    expectAt(600, 0, 1);
  });

  test('between sentences the last word stays', () {
    expectAt(1150, 0, 1);
    expectAt(1300, 1, 0);
  });

  test('after the end the last word of the story stays', () {
    expectAt(60000, 2, 1);
  });

  test('a sentence of one word', () {
    const one = ReaderSentence(
      index: 0,
      text: 'Run!',
      startMs: 100,
      endMs: 400,
      tokens: [
        ReaderToken(index: 0, start: 0, end: 3, startMs: 100, endMs: 400, clip: noClip, lemma: 'run', pos: 'VERB'),
      ],
    );
    expect(locate([one], 100), (sentence: 0, token: 0));
    expect(locate([one], 99), (sentence: null, token: null));
    expect(locate(const [], 100), (sentence: null, token: null));
  });
}
