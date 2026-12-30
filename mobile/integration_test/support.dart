import 'package:flutter_test/flutter_test.dart';
import 'package:reader/reader.dart';

import '../test/support/device.dart';

/// Lets the app run until [finder] finds something. Unlike `pumpAndSettle` it can wait for an answer of the server.
Future<void> waitFor(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(finder, findsWidgets);
}

/// The words that the marker visits while the story plays for [time].
Future<List<TokenRef>> follow(WidgetTester tester, Duration time) async {
  final seen = <TokenRef>[];
  final watch = Stopwatch()..start();
  while (watch.elapsed < time) {
    await tester.pump(const Duration(milliseconds: 40));
    final token = readerOf(tester).activeToken.value;
    if (token != null && (seen.isEmpty || seen.last != token)) seen.add(token);
  }
  return seen;
}
