import 'dart:convert';
import 'dart:io';

import 'package:api_client/api_client.dart';
import 'package:test/test.dart';

typedef Json = Map<String, Object?>;

/// The samples have every field of the contract; a test of the backend sees to that.
Json sample(String name) => jsonDecode(File('../../contracts/samples/$name.json').readAsStringSync()) as Json;

void main() {
  final roundTrips = <String, Json Function(Json)>{
    'base': (json) => BaseLayer.fromJson(json).toJson(),
    'support': (json) => SupportLayer.fromJson(json).toJson(),
    'timings': (json) => Timings.fromJson(json).toJson(),
    'words': (json) => WordClips.fromJson(json).toJson(),
    'current': (json) => CatalogPointer.fromJson(json).toJson(),
    'courses': (json) => CourseIndex.fromJson(json).toJson(),
    'config': (json) => RemoteConfig.fromJson(json).toJson(),
  };
  roundTrips.forEach((name, roundTrip) {
    test('$name.json is read without losing anything', () {
      expect(roundTrip(sample(name)), sample(name));
    });
  });

  test('catalog.json is read without losing anything', () {
    final expected = sample('catalog');
    final written = CatalogManifest.fromJson(expected).toJson();
    // The same moment; Dart writes it with milliseconds.
    expect(DateTime.parse(written.remove('generated_at')! as String), DateTime.utc(2027, 2, 1, 10));
    expect(written, expected..remove('generated_at'));
  });

  test('the fields of a story have their types', () {
    final base = BaseLayer.fromJson(sample('base'));
    final first = base.sentences.first;
    expect(base.additionalProperties, isEmpty);
    expect(base.paragraphs, [
      [0],
      [1],
    ]);
    expect(first.additionalProperties, isEmpty);
    expect(
      [for (final token in first.tokens) first.text.substring(token.start, token.end)],
      ['Deniz', 'gets', 'on', 'the', 'bus'],
    );
    expect(first.tokens.first.pos, BaseTokenPos.propn);
    expect(first.tokens.first.lexeme, isNull);
    expect(base.lexemes[first.tokens[1].lexeme]!.lemma, 'get');
    expect(base.questions.first.kind, BaseQuestionKind.mcq);
  });

  test('the catalog leads to the files of each voice', () {
    final catalog = CatalogManifest.fromJson(sample('catalog'));
    final files = catalog.stories.single.files;
    expect(files.narrations.keys, ['en-us-1', 'en-us-2']);
    expect(files.base2.path, startsWith('v1/stories/${catalog.stories.single.id}/base-'));
    expect(files.narrations['en-us-1']!.audio.bytes, 43000);
  });

  test('a field added later does not disturb this app', () {
    final layer = BaseLayer.fromJson({...sample('base'), 'added_later': 1});
    expect(layer.title, 'The Wrong Bus');
  });

  test('a value added later is kept as unknown', () {
    final token = BaseToken.fromJson({
      'index': 0,
      'start': 0,
      'end': 2,
      'lemma': 'oh',
      'pos': 'ADDED_LATER',
      'lexeme': null,
    });
    expect(token.pos, isA<BaseTokenPosUnknown>());
  });

  test('a file with a missing field is refused', () {
    for (final name in ['schema', 'story_id', 'sentences', 'lexemes']) {
      expect(() => BaseLayer.fromJson(sample('base')..remove(name)), throwsA(isA<Error>()), reason: name);
    }
  });
}
