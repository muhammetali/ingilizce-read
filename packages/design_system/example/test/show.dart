import 'package:design_system/design_system.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showcase/showcase.dart';

/// Shows the whole page at once, on a screen just as high as the page is.
Future<void> show(WidgetTester tester, PaperTheme paper, {double width = 390, double scale = 1}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 1000);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ShowcaseApp(paper: paper, textScale: scale));
  double hidden() => tester.state<ScrollableState>(find.byType(Scrollable).first).position.maxScrollExtent;
  // A list only guesses how long it is until all of it is built.
  for (var i = 0; i < 10 && hidden() > 0; i++) {
    tester.view.physicalSize += Offset(0, hidden().ceilToDouble());
    await tester.pump();
  }
  expect(hidden(), 0, reason: 'a part of the page is below the edge of the screen');
  // Not pumpAndSettle: the ring of a busy button never stops.
  await tester.pump(const Duration(seconds: 1));
}
