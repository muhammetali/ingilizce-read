import 'package:design_system/design_system.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showcase/showcase.dart';

/// Shows the whole page at once; nothing is left below the edge of the screen.
Future<void> show(WidgetTester tester, PaperTheme paper, {Size size = const Size(390, 4400), double scale = 1}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ShowcaseApp(paper: paper, textScale: scale));
  // Not pumpAndSettle: the ring of a busy button never stops.
  await tester.pump(const Duration(seconds: 1));
  final page = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
  expect(page.maxScrollExtent, 0, reason: 'the page has grown: give it a higher screen');
}
