import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:litline/core/network/server.dart';

export 'package:litline/core/network/server.dart' show Json;

const course = 'en-tr';

Json contractSample(String name) => switch (_handedOver) {
  '' => jsonDecode(File('../contracts/samples/$name.json').readAsStringSync()) as Json,
  final samples => (jsonDecode(samples) as Json)[name]! as Json,
};

/// All samples in one, for a test on a phone: there it cannot read the files of the repository.
const _handedOver = String.fromEnvironment('CONTRACT_SAMPLES');

/// The catalog of the contract, with [change] applied.
Json catalog([void Function(Json catalog)? change]) {
  final json = contractSample('catalog');
  change?.call(json);
  return json;
}

Json storyOf(Json catalog) => (catalog['stories']! as List<Object?>).single! as Json;

/// The content server: what was published, without a network.
class FakeContent implements HttpClientAdapter {
  final files = <String, List<int>>{};
  final asked = <String>[];

  /// When set, no request gets through.
  DioExceptionType? broken;

  /// When set, answers wait for it.
  Future<void>? hold;

  /// How many requests have no answer yet.
  int waiting = 0;

  String? _manifestPath;

  /// Lets the staff in. What it opens lies in [_preview], by address and query.
  String? staffToken;
  final _preview = <String, List<int>>{};

  /// Puts [catalog] up and gives back its hash.
  String publish(Json catalog, {int schema = publishedSchema, String? sha}) {
    final bytes = utf8.encode(jsonEncode(catalog));
    final hash = sha ?? sha256.convert(bytes).toString();
    _manifestPath = 'v1/courses/$course/catalog/$hash.json';
    files[_manifestPath!] = bytes;
    files[catalogPointerPath(course)] = utf8.encode(
      jsonEncode({
        'schema': schema,
        'course': course,
        'version': catalog['version'],
        'manifest': {'path': _manifestPath, 'sha256': hash, 'bytes': bytes.length},
      }),
    );
    return hash;
  }

  /// Puts the files of [count] stories up, made for each other as the publisher does it, and gives back the catalog
  /// that names them. The stories are called story-1, story-2 and so on; what they say is the sample of the contract,
  /// or [layers].
  Json stories(int count, {String title = 'The Wrong Bus', Map<String, Json>? layers}) => catalog((json) {
    final sample = jsonEncode(storyOf(json));
    final all = [
      for (var number = 1; number <= count; number++)
        _putStory(jsonDecode(sample) as Json, 'story-$number', title, layers)..['order'] = number,
    ];
    json['stories'] = all;
    ((json['units']! as List<Object?>).single! as Json)['stories'] = [for (final story in all) story['id']];
  });

  /// Puts stories up at several levels, from the easiest on, and gives back the catalog that names them: [counts] says
  /// how many there are at each. They are called A1-1, A1-2 and so on.
  Json levels(Map<String, int> counts) => catalog((json) {
    final story = jsonEncode(storyOf(json));
    final unit = (json['units']! as List<Object?>).single! as Json;
    final level = (json['levels']! as List<Object?>).first! as Json;
    List<String> names(String code) => [for (var number = 1; number <= counts[code]!; number++) '$code-$number'];
    json['levels'] = [
      for (final (index, code) in counts.keys.indexed) {...level, 'code': code, 'order': index + 1},
    ];
    json['units'] = [
      for (final code in counts.keys)
        if (names(code) case final stories when stories.isNotEmpty)
          {...unit, 'id': 'unit-$code', 'level': code, 'order': 1, 'stories': stories},
    ];
    json['stories'] = [
      for (final code in counts.keys)
        for (final (index, name) in names(code).indexed)
          _putStory(jsonDecode(story) as Json, name, name, null)
            ..addAll({'unit': 'unit-$code', 'level': code, 'order': index + 1}),
    ];
  });

  Json _putStory(Json story, String id, String title, Map<String, Json>? layers) {
    String put(Object? file, List<int> bytes) {
      final reference = file! as Json;
      final hash = sha256.convert(bytes).toString();
      final short = hash.substring(0, 16);
      final name = (reference['path']! as String).split('/').last.replaceFirst(RegExp(r'[0-9a-f]{16}(?=\.)'), short);
      final path = 'v1/stories/$id/$name';
      files[path] = bytes;
      reference.addAll({'path': path, 'sha256': hash, 'bytes': bytes.length});
      return short;
    }

    String layer(Object? file, String sample, Json change) =>
        put(file, utf8.encode(jsonEncode({...layers?[sample] ?? contractSample(sample), 'story_id': id, ...change})));

    final parts = story['files']! as Json;
    final base = layer(parts['base'], 'base', {'title': title});
    layer(parts['support'], 'support', {'base_hash': base});
    for (final MapEntry(key: voice, :value) in (parts['narrations']! as Json).entries) {
      final narration = value! as Json;
      final audio = put(narration['audio'], utf8.encode('$voice reads $id'));
      final words = put(narration['words_audio'], utf8.encode('$voice says the words of $id'));
      layer(narration['timings'], 'timings', {'voice': voice, 'base_hash': base, 'audio_hash': audio});
      layer(narration['words'], 'words', {'voice': voice, 'base_hash': base, 'audio_hash': words});
    }
    return story..addAll({'id': id, 'title': title});
  }

  /// Offers [catalog], made by [stories], in the preview as the API does it, to those who bring [token].
  void review(Json catalog, {required String token}) {
    staffToken = token;
    _preview.clear();
    final offered = jsonDecode(jsonEncode(catalog)) as Json;
    for (final story in (offered['stories']! as List<Object?>).cast<Json>()) {
      final id = story['id']! as String;
      final parts = story['files']! as Json;
      Object? read(Object? file) => jsonDecode(utf8.decode(files[(file! as Json)['path']]!));
      final layers = {
        for (final layer in ['base', 'support']) layer: read(parts[layer]),
      };
      for (final MapEntry(key: voice, :value) in (parts['narrations']! as Json).entries) {
        final narration = value! as Json;
        final address = '${previewStoryPath(id)}?support=tr&voice=$voice';
        final sounds = {'audio': 'audio', 'words_audio': 'words'};
        final answer = {
          ...layers,
          for (final layer in ['timings', 'words']) layer: read(narration[layer]),
          for (final MapEntry(key: sound, value: name) in sounds.entries)
            '${sound}_url': '${previewStoryPath(id)}/$voice/$name',
        };
        for (final sound in sounds.keys) {
          final file = narration[sound]! as Json;
          _preview[answer['${sound}_url']! as String] = files[file['path']]!;
          file['path'] = answer['${sound}_url'];
        }
        _preview[address] = utf8.encode(jsonEncode(answer));
        for (final layer in [parts['base'], parts['support'], narration['timings'], narration['words']]) {
          (layer! as Json)['path'] = address;
        }
      }
    }
    _preview['$previewCatalogPath?course=$course'] = utf8.encode(jsonEncode(offered));
  }

  int get manifestsRead => asked.where((path) => path.contains('/catalog/')).length;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancelled) async {
    waiting++;
    await hold;
    waiting--;
    if (broken case final type?) throw DioException(requestOptions: options, type: type);
    final path = options.uri.path.replaceFirst('/content/', '');
    asked.add(path);
    final isPreview = path.startsWith('/v1/preview/');
    if (isPreview && options.headers['authorization'] != 'Bearer $staffToken') return ResponseBody.fromString('', 401);
    final file = isPreview ? _preview['$path${options.uri.hasQuery ? '?${options.uri.query}' : ''}'] : files[path];
    return file == null ? ResponseBody.fromString('', 404) : ResponseBody.fromBytes(file, 200);
  }

  @override
  void close({bool force = false}) {}
}
