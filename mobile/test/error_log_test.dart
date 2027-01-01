import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/error_log.dart';

void main() {
  test('the app from a shop writes an error to the log of the phone, with where it came from', () {
    final written = <String?>[];
    final before = debugPrint;
    debugPrint = (message, {wrapWidth}) => written.add(message);
    addTearDown(() => debugPrint = before);

    logError(StateError('the page is gone'), StackTrace.fromString('#0 open'), released: true);

    expect(written.single, allOf(contains('litline'), contains('the page is gone'), contains('#0 open')));
  });
}
