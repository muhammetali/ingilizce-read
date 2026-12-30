import 'dart:convert';
import 'dart:io';

import 'package:api_client/api_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/network/content_client.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/network/server.dart';

import 'support/fake_content.dart';

/// With real connections to a server on this computer.
void main() {
  late HttpServer server;
  late ContentClient client;
  final content = FakeContent();
  late void Function(HttpRequest request) answer;

  // Tests with widgets have no network at all.
  setUpAll(() => HttpOverrides.global = null);

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    answer = (request) {
      final file = content.files[request.uri.path.replaceFirst('/content/', '')];
      if (file == null) request.response.statusCode = 404;
      request.response
        ..add(file ?? [])
        ..close().ignore();
    };
    server.listen((request) => answer(request));
    const short = Duration(milliseconds: 200);
    final dio = Dio(BaseOptions(connectTimeout: short, receiveTimeout: short));
    addTearDown(dio.close);
    client = ContentClient(Server(dio, Uri.parse('http://127.0.0.1:${server.port}/content/')));
  });
  tearDown(() => server.close(force: true));

  test('reads the pointer and the catalog it names', () async {
    final hash = content.publish(catalog());
    final pointer = await client.pointer(course);
    expect(pointer.manifest.sha256, hash);
    expect((await client.manifest(pointer.manifest)).course, course);
  });

  group('the staff', () {
    late List<HttpRequest> asked;
    late Server staff;
    final base = Uri(scheme: 'http', host: '127.0.0.1');
    setUp(() {
      asked = [];
      answer = (request) {
        asked.add(request);
        request.response.close().ignore();
      };
      final dio = Dio();
      addTearDown(dio.close);
      staff = Server(dio, base.replace(port: server.port), token: 'secret-of-the-staff');
    });

    test('brings its token, and the query of an address stays', () async {
      await staff.get('/v1/preview/stories/one?support=tr&voice=en-us-1');
      final request = asked.single;
      expect(request.uri.path, '/v1/preview/stories/one');
      expect(request.uri.queryParameters, {'support': 'tr', 'voice': 'en-us-1'});
      expect(request.headers.value('authorization'), 'Bearer secret-of-the-staff');
    });

    test('alone brings one', () async {
      final dio = Dio();
      addTearDown(dio.close);
      await Server(dio, base.replace(port: server.port)).get('/v1/config');
      expect(asked.single.headers.value('authorization'), isNull);
      expect(asked.single.uri.hasQuery, isFalse);
    });

    test('is not led to another address with it', () async {
      answer = (request) {
        asked.add(request);
        request.response.redirect(Uri.parse('/elsewhere')).ignore();
      };
      await expectLater(staff.get('/v1/preview/catalog'), throwsA(isA<ServerFailure>()));
      expect(asked, hasLength(1));
    });

    test('finds its token in nothing that is written down', () async {
      Future<Object> failure() async {
        try {
          return await staff.get('/v1/preview/catalog');
        } on Object catch (error) {
          return error;
        }
      }

      answer = (request) {
        request.response.statusCode = 401;
        request.response.close().ignore();
      };
      expect(await failure(), isA<ServerFailure>().having((it) => '$it', 'its text', isNot(contains('secret'))));
      await server.close(force: true);
      expect(await failure(), isA<OfflineFailure>().having((it) => '$it', 'its text', isNot(contains('secret'))));
    });
  });

  test('a file that is not there is a failure of the server', () async {
    await expectLater(
      client.pointer('xx-yy'),
      throwsA(isA<ServerFailure>().having((failure) => failure.status, 'status', 404)),
    );
  });

  test('a server that says nothing is given up', () async {
    answer = (request) {};
    await expectLater(client.pointer(course), throwsA(isA<TimeoutFailure>()));
  });

  test('a server that stops in the middle is given up', () async {
    answer = (request) {
      request.response
        ..contentLength = 100
        ..write('{')
        ..flush().ignore();
    };
    await expectLater(client.pointer(course), throwsA(isA<TimeoutFailure>()));
  });

  test('no server means no connection', () async {
    await server.close(force: true);
    await expectLater(client.pointer(course), throwsA(isA<OfflineFailure>()));
  });

  test('a connection that breaks on the way means no connection', () async {
    answer = (request) async {
      final socket = await request.response.detachSocket(writeHeaders: false);
      socket.write('HTTP/1.1 200 OK\r\ncontent-length: 100\r\n\r\n{');
      await socket.flush();
      socket.destroy();
    };
    await expectLater(client.pointer(course), throwsA(isA<OfflineFailure>()));
  });

  test('what cannot be read is refused', () async {
    for (final text in ['', 'no json', '[]', '{}', '{"schema": "1"}', '{"schema": 1}']) {
      content.files[catalogPointerPath(course)] = utf8.encode(text);
      await expectLater(client.pointer(course), throwsA(isA<IntegrityFailure>()), reason: text);
    }
  });

  test('a newer form is told apart from a broken file', () async {
    content.files[catalogPointerPath(course)] = utf8.encode('{"schema": ${publishedSchema + 1}, "other": true}');
    await expectLater(
      client.pointer(course),
      throwsA(isA<UnsupportedSchemaFailure>().having((failure) => failure.schema, 'schema', publishedSchema + 1)),
    );
  });
}
