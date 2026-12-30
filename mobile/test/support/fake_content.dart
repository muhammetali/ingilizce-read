import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:litline/core/network/server.dart';

export 'package:litline/core/network/server.dart' show Json;

const course = 'en-tr';

Json contractSample(String name) => jsonDecode(File('../contracts/samples/$name.json').readAsStringSync()) as Json;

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

  int get manifestsRead => asked.where((path) => path.contains('/catalog/')).length;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancelled) async {
    waiting++;
    await hold;
    waiting--;
    if (broken case final type?) throw DioException(requestOptions: options, type: type);
    final path = options.uri.path.replaceFirst('/content/', '');
    asked.add(path);
    final file = files[path];
    return file == null ? ResponseBody.fromString('', 404) : ResponseBody.fromBytes(file, 200);
  }

  @override
  void close({bool force = false}) {}
}
