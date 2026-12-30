import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/network/failures.dart';
import 'package:riverpod/riverpod.dart';

/// Reads published files. Everything that goes wrong comes out as a [Failure].
class ContentClient {
  ContentClient(this._dio, this._base);

  final Dio _dio;
  final Uri _base;

  /// The file that says which catalog a course has now.
  Future<CatalogPointer> pointer(String course) async {
    final path = catalogPointerPath(course);
    return _document(path, await _bytes(path), CatalogPointer.fromJson);
  }

  Future<CatalogManifest> manifest(FileRef file) async =>
      _document(file.path, await this.file(file), CatalogManifest.fromJson);

  /// A file that never changes, exactly as it was published.
  Future<Uint8List> file(FileRef file) async {
    final bytes = await _bytes(file.path);
    if (sha256.convert(bytes).toString() != file.sha256) throw IntegrityFailure(file.path);
    return bytes;
  }

  Future<Uint8List> _bytes(String path) async {
    final address = _base.replace(
      pathSegments: [..._base.pathSegments.where((part) => part.isNotEmpty), ...path.split('/')],
    );
    try {
      final response = await _dio.getUri<Uint8List>(address, options: Options(responseType: ResponseType.bytes));
      return response.data!;
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  static T _document<T>(String path, Uint8List bytes, T Function(Map<String, Object?>) read) {
    final int schema;
    final Map<String, Object?> json;
    try {
      json = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
      schema = json['schema']! as int;
    } on Object {
      throw IntegrityFailure(path);
    }
    // Before anything else is read: a newer file may look different everywhere else.
    if (schema > publishedSchema) throw UnsupportedSchemaFailure(schema);
    try {
      return read(json);
    } on Object {
      throw IntegrityFailure(path);
    }
  }

  static Failure _failure(DioException error) => switch (error.type) {
    DioExceptionType.connectionTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.receiveTimeout ||
    DioExceptionType.transformTimeout => const TimeoutFailure(),
    DioExceptionType.connectionError => const OfflineFailure(),
    // The connection broke while the answer was on its way.
    DioExceptionType.unknown when error.error is IOException => const OfflineFailure(),
    DioExceptionType.badResponse ||
    DioExceptionType.badCertificate ||
    DioExceptionType.cancel ||
    DioExceptionType.unknown => ServerFailure(error.response?.statusCode),
  };
}

/// How long the server may stay silent, before the answer and between its parts.
const patience = Duration(seconds: 5);

Dio newDio() => Dio(BaseOptions(connectTimeout: patience, receiveTimeout: patience));

final dioProvider = Provider<Dio>((ref) {
  final dio = newDio();
  ref.onDispose(dio.close);
  return dio;
});

final contentClientProvider = Provider<ContentClient>(
  (ref) => ContentClient(ref.watch(dioProvider), ref.watch(envProvider).contentBase),
);
