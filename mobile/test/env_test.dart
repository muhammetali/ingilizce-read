import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/config/env.dart';

void main() {
  final example = (jsonDecode(File('env/example.json').readAsStringSync()) as Map<String, Object?>)
      .cast<String, String>();

  test('the example has everything the app needs', () {
    final env = Env.from(example);
    expect(env.environment, AppEnvironment.dev);
    expect(env.apiBase, Uri.parse('http://localhost:8080'));
    expect(env.contentBase, Uri.parse('http://localhost:8080/content'));
    expect(env.siteBase, Uri.parse('http://litline.localhost:8080'));
    expect(env.course, 'en-tr');
  });

  test('a missing value stops the app and is named', () {
    for (final name in example.keys) {
      expect(
        () => Env.from({...example, name: ''}),
        throwsA(isA<StateError>().having((error) => error.message, 'message', contains(name))),
      );
    }
    // Tests are built without the values, just like a build where they were forgotten.
    expect(Env.ofThisBuild, throwsStateError);
  });

  test('a value that makes no sense stops the app', () {
    for (final wrong in [
      {'APP_ENV': 'test'},
      {'API_BASE_URL': 'localhost:8080'},
      {'CONTENT_BASE_URL': 'https://'},
      {'SITE_BASE_URL': 'site'},
    ]) {
      expect(() => Env.from({...example, ...wrong}), throwsA(isA<Error>()), reason: '$wrong');
    }
  });
}
