import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reader/reader.dart';

import 'support.dart';

void main() {
  final sentences = sampleStory().sentences;

  void expectAt(int ms, int? sentence, int? token) {
    expect(locate(sentences, ms), (sentence: sentence, token: token), reason: '$ms ms');
  }

  test('the app and the review page of the panel find the same word', () {
    final sample =
        jsonDecode(File('../../contracts/behaviour/positions.json').readAsStringSync()) as Map<String, Object?>;
    final timed = [
      for (final entry in (sample['sentences']! as List).cast<Map<String, Object?>>())
        ReaderSentence(
          index: entry['index']! as int,
          text: '',
          startMs: entry['start_ms']! as int,
          endMs: entry['end_ms']! as int,
          tokens: [
            for (final [index as int, start as int, end as int] in (entry['tokens']! as List).cast<List<Object?>>())
              ReaderToken(index: index, start: 0, end: 0, startMs: start, endMs: end, clip: noClip, lemma: '', pos: ''),
          ],
        ),
    ];
    for (final example in (sample['cases']! as List).cast<Map<String, Object?>>()) {
      final found = locate(timed, example['at_ms']! as int);
      expect(found, (sentence: example['sentence'], token: example['token']), reason: '${example['because']}');
    }
    // The marker runs ahead of the sound by the lead that the server sends.
    for (final example in (sample['lead_cases']! as List).cast<Map<String, Object?>>()) {
      final found = locate(timed, (example['at_ms']! as int) + (example['lead_ms']! as int));
      expect(found, (sentence: example['sentence'], token: example['token']), reason: '${example['because']}');
    }
  });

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
