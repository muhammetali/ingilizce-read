import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:litline/core/network/failures.dart';
import 'package:riverpod/riverpod.dart';

typedef Json = Map<String, Object?>;

/// Asks one address for files and answers. Everything that goes wrong comes out as a [Failure].
class Server {
  Server(this._dio, this._base, {this._token});

  final Dio _dio;
  final Uri _base;

  /// Of the staff, for what is not open to everybody.
  final String? _token;

  /// [path] may bring a query along. [onReceived] hears how many bytes have come so far. When [cancelled] ends, the request is given up.
  Future<Uint8List> get(String path, {void Function(int bytes)? onReceived, Future<void>? cancelled}) async {
    final token = CancelToken();
    unawaited(cancelled?.then((_) => token.cancel()));
    final wanted = Uri.parse(path);
    final address = _base.replace(
      pathSegments: [
        for (final part in [..._base.pathSegments, ...wanted.pathSegments])
          if (part.isNotEmpty) part,
      ],
      query: wanted.hasQuery ? wanted.query : null,
    );
    try {
      final response = await _dio.getUri<Uint8List>(
        address,
        options: Options(
          responseType: ResponseType.bytes,
          headers: {if (_token case final token?) HttpHeaders.authorizationHeader: 'Bearer $token'},
          // The token is for this address alone.
          followRedirects: _token == null,
        ),
        onReceiveProgress: (received, _) => onReceived?.call(received),
        cancelToken: token,
      );
      return response.data!;
    } on DioException catch (error) {
      throw _failure(error);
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
    DioExceptionType.cancel => const CancelledFailure(),
    DioExceptionType.badResponse ||
    DioExceptionType.badCertificate ||
    DioExceptionType.unknown => ServerFailure(error.response?.statusCode),
  };
}

/// Reads an answer. What is not what [path] should hold is an [IntegrityFailure].
T readJson<T>(String path, Uint8List bytes, T Function(Json json) read) {
  try {
    return read(jsonDecode(utf8.decode(bytes)) as Json);
  } on Failure {
    rethrow;
  } on Object {
    throw IntegrityFailure(path);
  }
}

/// How long the server may stay silent, before the answer and between its parts.
const patience = Duration(seconds: 5);

Dio newDio() => Dio(BaseOptions(connectTimeout: patience, receiveTimeout: patience));

final dioProvider = Provider<Dio>((ref) {
  final dio = newDio();
  ref.onDispose(dio.close);
  return dio;
});
