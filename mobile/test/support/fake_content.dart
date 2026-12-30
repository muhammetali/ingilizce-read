import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:litline/core/network/server.dart';

export 'package:litline/core/network/server.dart' show Json;

const course = 'en-tr';

/// The catalog of the contract, with [change] applied.
Json catalog([void Function(Json catalog)? change]) {
  final json = jsonDecode(File('../contracts/samples/catalog.json').readAsStringSync()) as Json;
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

  int get manifestsRead => asked.where((path) => path.contains('/catalog/')).length;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancelled) async {
    await hold;
    if (broken case final type?) throw DioException(requestOptions: options, type: type);
    final path = options.uri.path.replaceFirst('/content/', '');
    asked.add(path);
    final file = files[path];
    return file == null ? ResponseBody.fromString('', 404) : ResponseBody.fromBytes(file, 200);
  }

  @override
  void close({bool force = false}) {}
}
