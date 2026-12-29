import 'package:flutter_test/flutter_test.dart';
import 'package:reader/reader.dart';
import 'package:reader_app/pack.dart';
import 'package:reader_app/settings.dart';

Map<String, Object?> base() => {
  'title': 'Sample',
  'paragraphs': <Object?>[
    <Object?>[0],
  ],
  'sentences': <Object?>[
    <String, Object?>{
      'index': 0,
      // The first character takes two UTF-16 code units.
      'text': '😀 get on.',
      'tokens': <Object?>[
        <String, Object?>{'start': 2, 'end': 5, 'lemma': 'get', 'pos': 'VERB', 'lexeme': 'get|VERB'},
        <String, Object?>{'start': 6, 'end': 8, 'lemma': 'on', 'pos': 'ADP', 'lexeme': null},
      ],
      'chunks': <Object?>[
        <String, Object?>{'index': 0, 'start_token': 0, 'end_token': 1, 'kind': 'phrasal_verb'},
      ],
    },
  ],
};

Map<String, Object?> support({String hash = 'abc'}) => {
  'base_hash': hash,
  'title': 'Örnek',
  'sentences': <Object?>[
    <String, Object?>{
      'translation': 'Bin.',
      'note': null,
      'tokens': <Object?>[
        <String, Object?>{'gloss': 'binmek', 'note': null},
        <String, Object?>{'gloss': 'üstüne', 'note': 'get on'},
      ],
      'chunks': <Object?>[
        <String, Object?>{'gloss': '(taşıta) binmek', 'note': null},
      ],
    },
  ],
};

Map<String, Object?> timings() => {
  'base_hash': 'abc',
  'duration_ms': 1200,
  'sentences': <Object?>[
    <String, Object?>{
      'start_ms': 200,
      'end_ms': 800,
      'tokens': <Object?>[
        <Object?>[0, 200, 500],
        <Object?>[1, 550, 800],
      ],
    },
  ],
};

Map<String, Object?> words({String hash = 'abc'}) => {
  'base_hash': hash,
  'clips': <Object?>[
    <Object?>[0, 700],
    <Object?>[700, 1500],
  ],
  'sentences': <Object?>[
    <Object?>[1, 0],
  ],
};

void main() {
  test('the three layers become one story', () {
    final story = readStory(base: base(), support: support(), timings: timings(), words: words());
    final sentence = story.sentences.single;
    expect(story.supportTitle, 'Örnek');
    expect(story.duration, const Duration(milliseconds: 1200));
    expect(sentence.translation, 'Bin.');
    expect(sentence.text.substring(sentence.tokens[0].start, sentence.tokens[0].end), 'get');
    expect(sentence.text.substring(sentence.tokens[1].start, sentence.tokens[1].end), 'on');
    expect(sentence.tokens[1].startMs, 550);
    expect(
      sentence.tokens[0].clip,
      const AudioClip(from: Duration(milliseconds: 700), to: Duration(milliseconds: 1500)),
    );
    expect(sentence.tokens[1].gloss, 'üstüne');
    expect(sentence.chunkOf(1)!.gloss, '(taşıta) binmek');
  });

  test('layers of different versions are refused', () {
    expect(
      () => readStory(
        base: base(),
        support: support(hash: 'old'),
        timings: timings(),
        words: words(),
      ),
      throwsFormatException,
    );
    expect(
      () => readStory(
        base: base(),
        support: support(),
        timings: timings(),
        words: words(hash: 'old'),
      ),
      throwsFormatException,
    );
  });

  test('a broken word recording is an error, not a shift of the words after it', () {
    final broken = words()
      ..['clips'] = <Object?>[
        <Object?>[0],
        <Object?>[700, 1500],
      ];
    expect(() => readStory(base: base(), support: support(), timings: timings(), words: broken), throwsStateError);
  });

  test('defaults follow the level until the reader chooses', () {
    final settings = ReaderSettings();
    expect(settings.speedFor('A1'), calmSpeed);
    expect(settings.speedFor('B1'), normalSpeed);
    expect(settings.translationFor('A1'), TranslationMode.shown);
    expect(settings.translationFor('A2'), TranslationMode.onTap);
    expect(settings.translationFor('B2'), TranslationMode.hidden);

    settings
      ..speed = slowSpeed
      ..translation = TranslationMode.hidden;
    expect(settings.speedFor('B2'), slowSpeed);
    expect(settings.translationFor('A1'), TranslationMode.hidden);
  });
}
