import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/content/reader_story.dart';
import 'package:litline/core/content/story_pack.dart';
import 'package:litline/core/network/failures.dart';

import 'support/fake_content.dart';

const layers = ['base', 'support', 'timings', 'words'];

/// The layers of the contract, with [change] applied to the one called [layer].
List<Uint8List> pack([String? layer, void Function(Json layer)? change]) => [
  for (final name in layers) utf8.encode(jsonEncode(_changed(name, name == layer ? change : null))),
];

Json _changed(String name, void Function(Json layer)? change) {
  final json = contractSample(name);
  change?.call(json);
  return json;
}

Json sentence(Json layer, int index) => (layer['sentences']! as List<Object?>)[index]! as Json;

void main() {
  final sample = StoryPack.read(pack());

  group('reading the layers', () {
    test('the sample of the contract fits', () {
      expect(sample.base.title, 'The Wrong Bus');
      expect(sample.support.title, 'Yanlış otobüs');
    });

    void refuses(String name, String layer, void Function(Json layer) change) => test('refuses $name', () {
      expect(() => StoryPack.read(pack(layer, change)), throwsA(isA<IntegrityFailure>()));
    });

    refuses('the help of another story', 'support', (json) => json['story_id'] = 'another');
    refuses('the word sounds of another voice', 'words', (json) => json['voice'] = 'en-us-2');
    refuses('a sentence without times', 'timings', (json) => (json['sentences']! as List<Object?>).removeLast());
    refuses('a word without help', 'support', (json) => (sentence(json, 0)['tokens']! as List<Object?>).removeLast());
    refuses('a phrase without help', 'support', (json) => sentence(json, 0)['chunks'] = <Object?>[]);

    refuses('a question without help', 'support', (json) => (json['questions']! as List<Object?>).removeLast());
    refuses(
      'an answer from a sentence that is not there',
      'base',
      (json) => ((json['questions']! as List<Object?>).last! as Json)['evidence_sentence'] = 2,
    );
    for (final (key, value) in [('sentence_index', 2), ('token_index', 5)]) {
      refuses(
        'a word to ask for that is not there, by its $key',
        'support',
        (json) => ((json['vocab_items']! as List<Object?>).first! as Json)[key] = value,
      );
    }

    // What the reader and the quiz look up by number has to be there, or they would stop where nobody expects it.
    Json first(Json layer, String list) => (layer[list]! as List<Object?>).first! as Json;
    Json word(Json layer) => first(sentence(layer, 0), 'tokens');
    for (final (name, start, end) in [('ends after its sentence', 0, 99), ('ends before it begins', 5, 4)]) {
      refuses('a word that $name', 'base', (json) => word(json).addAll({'start': start, 'end': end}));
    }
    refuses('a word that begins before its sentence', 'base', (json) => word(json)['start'] = -1);
    for (final (name, start, end) in [('reaches beyond its sentence', 1, 9), ('ends before it begins', 2, 1)]) {
      refuses(
        'a phrase that $name',
        'base',
        (json) => first(sentence(json, 0), 'chunks').addAll({'start_token': start, 'end_token': end}),
      );
    }
    for (final sentence in [2, -1]) {
      refuses('a paragraph with sentence $sentence, which is not there', 'base', (json) {
        json['paragraphs'] = [
          [0, sentence],
        ];
      });
    }
    for (final answer in [3, -1]) {
      refuses(
        'a question whose answer is option $answer, which is not there',
        'base',
        (json) => first(json, 'questions')['answer'] = answer,
      );
      refuses(
        'a word to ask for whose answer is option $answer, which is not there',
        'support',
        (json) => first(json, 'vocab_items')['answer'] = answer,
      );
    }
    refuses(
      'an answer from a sentence before the first',
      'base',
      (json) => first(json, 'questions')['evidence_sentence'] = -1,
    );
    for (final key in ['sentence_index', 'token_index']) {
      refuses(
        'a word to ask for before the first, by its $key',
        'support',
        (json) => first(json, 'vocab_items')[key] = -1,
      );
    }
    refuses('a word without the time it ends', 'timings', (json) {
      (sentence(json, 0)['tokens']! as List<Object?>)[0] = [0, 200];
    });
    for (final clip in [10, -1]) {
      refuses('a word whose sound is recording $clip, which is not there', 'words', (json) {
        ((json['sentences']! as List<Object?>).first! as List<Object?>)[0] = clip;
      });
    }
    refuses('a recording without its end', 'words', (json) => (json['clips']! as List<Object?>)[0] = [320]);

    test('refuses a form it does not know', () {
      expect(
        () => StoryPack.read(pack('base', (json) => json['schema'] = 99)),
        throwsA(isA<UnsupportedSchemaFailure>()),
      );
    });

    test('knows whether the layers were made for the files', () {
      const audio = '1a2b3c4d5e6f7081', words = '5e6f70811a2b3c4d', base = 'e7729b445e9ff30c';
      expect(sample.madeFor(base: '${base}0', audio: '${audio}0', wordsAudio: '${words}0'), isTrue);
      expect(sample.madeFor(base: 'x', audio: '${audio}0', wordsAudio: '${words}0'), isFalse);
      expect(sample.madeFor(base: '${base}0', audio: 'x', wordsAudio: '${words}0'), isFalse);
      expect(sample.madeFor(base: '${base}0', audio: '${audio}0', wordsAudio: 'x'), isFalse);
    });
  });

  group('what the reader shows', () {
    final story = readerStory(sample);

    test('every word has its text, its help, its time and its sound', () {
      expect(story.supportTitle, 'Yanlış otobüs');
      expect(story.duration, const Duration(milliseconds: 5400));
      final first = story.sentences.first;
      expect((first.text, first.translation), ('Deniz gets on the bus.', 'Deniz otobüse biner.'));
      final word = first.tokens[1];
      expect(first.text.substring(word.start, word.end), 'gets');
      expect((word.gloss, word.note, word.lemma, word.lexemeKey), ('biner', 'get on: binmek', 'get', 'get|VERB'));
      expect((word.startMs, word.endMs), (660, 930));
      expect(word.clip.from, const Duration(milliseconds: 1320));
      expect(first.chunkOf(2)?.gloss, '(taşıta) binmek');
      expect(first.tokens.first.lexemeKey, isNull);
    });

    test('a word that comes again has the same sound', () {
      expect(story.sentences[1].tokens.last.clip, story.sentences.first.tokens.first.clip);
    });

    test('the published places count characters, those of Dart count half of an emoji', () {
      expect(utf16Offsets('a😀b'), [0, 1, 3, 4]);
      expect(utf16Offsets('ığ'), [0, 1, 2]);
      final moved = StoryPack.read(
        pack('base', (json) {
          final first = sentence(json, 0);
          first['text'] = '😀 ${first['text']}';
          for (final token in first['tokens']! as List<Object?>) {
            (token! as Json)
              ..['start'] = ((token as Json)['start']! as int) + 2
              ..['end'] = (token['end']! as int) + 2;
          }
        }),
      );
      final changed = readerStory(moved).sentences.first;
      expect(changed.text.substring(changed.tokens.first.start, changed.tokens.first.end), 'Deniz');
    });
  });
}
