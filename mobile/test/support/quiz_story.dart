import 'fake_content.dart';

/// The layers of a story long enough for every kind of question: six sentences, three questions about the story and
/// four about its words. The right answer always comes first.
Map<String, Json> quizStory() {
  const sentences = [
    ('Deniz buys a ticket.', 'Deniz bir bilet alır.'),
    ('The driver looks at the ticket.', 'Şoför bilete bakar.'),
    ('It is raining.', 'Yağmur yağıyor.'),
    ('She opens her bag again.', 'Çantasını yeniden açar.'),
    ('The bus is late today.', 'Otobüs bugün geç kaldı.'),
    ('Nobody knows the way.', 'Yolu kimse bilmiyor.'),
  ];
  const questions = [
    (0, 'What does Deniz buy?', 'Deniz ne alır?', ['A ticket', 'A bag', 'A bus'], 'Bilet alır.'),
    (1, 'Who looks at the ticket?', 'Bilete kim bakar?', ['The driver', 'Nobody', 'A friend'], 'Şoför bakar.'),
    (4, 'What is late?', 'Ne geç kaldı?', ['The bus', 'The train', 'The driver'], 'Otobüs geç kaldı.'),
  ];
  const words = [
    (0, 3, ['bilet', 'çanta', 'yol']),
    (1, 1, ['şoför', 'yolcu', 'doktor']),
    (4, 3, ['geç', 'erken', 'hızlı']),
    (3, 3, ['çanta', 'bilet', 'kapı']),
  ];
  const wordMs = 300, sentenceMs = 3000;

  final tokens = [for (final (text, _) in sentences) RegExp(r'\w+').allMatches(text).toList()];
  String? lexeme(String word) => word == 'Deniz' ? null : '${word.toLowerCase()}|NOUN';
  final lexemes = {
    for (final sentence in tokens)
      for (final word in sentence) ?lexeme(word[0]!),
  };
  List<Object?> eachSentence(Json Function(int index) make) => [
    for (var index = 0; index < sentences.length; index++) <String, Object?>{'index': index, ...make(index)},
  ];
  final starts = [for (var index = 0; index < sentences.length; index++) index * sentenceMs + 200];

  return {
    'base': {
      ...contractSample('base'),
      'paragraphs': [
        [for (var index = 0; index < sentences.length; index++) index],
      ],
      'sentences': eachSentence(
        (index) => {
          'text': sentences[index].$1,
          'tokens': [
            for (final (place, word) in tokens[index].indexed)
              {
                'index': place,
                'start': word.start,
                'end': word.end,
                'lemma': word[0]!.toLowerCase(),
                'pos': word[0] == 'Deniz' ? 'PROPN' : 'NOUN',
                'lexeme': lexeme(word[0]!),
              },
          ],
          'chunks': <Object?>[],
        },
      ),
      'questions': <Object?>[
        for (final (index, (evidence, prompt, _, options, _)) in questions.indexed)
          {
            'index': index,
            'kind': 'mcq',
            'prompt': prompt,
            'options': options,
            'answer': 0,
            'evidence_sentence': evidence,
          },
      ],
      'lexemes': {
        for (final key in lexemes) key: {'lemma': key.split('|').first, 'pos': 'NOUN', 'level': 'A1'},
      },
    },
    'support': {
      ...contractSample('support'),
      'sentences': eachSentence(
        (index) => {
          'translation': sentences[index].$2,
          'note': null,
          'tokens': [
            for (final (place, word) in tokens[index].indexed)
              {'index': place, 'gloss': '${word[0]} (tr)', 'note': null},
          ],
          'chunks': <Object?>[],
        },
      ),
      'questions': [
        for (final (index, (_, _, prompt, options, explanation)) in questions.indexed)
          {'index': index, 'prompt': prompt, 'options': options, 'explanation': explanation},
      ],
      'vocab_items': [
        for (final (index, (sentence, token, options)) in words.indexed)
          {'index': index, 'sentence_index': sentence, 'token_index': token, 'options': options, 'answer': 0},
      ],
      'lexemes': {
        // Without a part that they all share, or none of them could be a wrong answer beside another one.
        for (final key in lexemes) key: {'gloss': 'tr $key'},
      },
    },
    'timings': {
      ...contractSample('timings'),
      'duration_ms': sentences.length * sentenceMs,
      'sentences': eachSentence(
        (index) => {
          'start_ms': starts[index],
          'end_ms': starts[index] + tokens[index].length * wordMs,
          'tokens': [
            for (var place = 0; place < tokens[index].length; place++)
              [place, starts[index] + place * wordMs, starts[index] + (place + 1) * wordMs],
          ],
        },
      ),
    },
    'words': {
      ...contractSample('words'),
      'clips': [
        [100, 400],
      ],
      'sentences': <Object?>[
        for (final sentence in tokens) [for (final _ in sentence) 0],
      ],
    },
  };
}
