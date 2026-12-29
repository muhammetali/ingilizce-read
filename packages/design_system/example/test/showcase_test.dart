import 'package:design_system/design_system.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:showcase/showcase.dart';

/// Shows the whole page at once; nothing is left below the edge of the screen.
Future<void> show(WidgetTester tester, PaperTheme paper, {Size size = const Size(390, 3900), double scale = 1}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ShowcaseApp(paper: paper, textScale: scale));
  // Not pumpAndSettle: the ring of a busy button never stops.
  await tester.pump(const Duration(seconds: 1));
}

/// Compares with the picture. In tests Flutter draws shadows as solid bars unless told otherwise.
Future<void> expectPicture(WidgetTester tester, String name) async {
  debugDisableShadows = false;
  try {
    for (final object in tester.renderObjectList(find.byType(DecoratedBox))) {
      object.markNeedsPaint();
    }
    await tester.pump();
    await expectLater(find.byType(ShowcaseApp), matchesGoldenFile('goldens/$name.png'));
  } finally {
    debugDisableShadows = true;
  }
}

void main() {
  for (final paper in PaperTheme.values) {
    testWidgets('the components on ${paper.name} paper', (tester) async {
      await show(tester, paper);
      await expectPicture(tester, 'components_${paper.name}');
    });

    testWidgets('a sheet on ${paper.name} paper', (tester) async {
      await show(tester, paper);
      await tester.tap(find.text('Alt sayfayı aç'));
      await tester.pump();
      tester.view.physicalSize = const Size(390, 400);
      await tester.pump(const Duration(seconds: 1));
      await expectPicture(tester, 'sheet_${paper.name}');
    });
  }

  for (final width in [320.0, 390.0]) {
    testWidgets('nothing is cut off at text size 1.6 on a phone $width wide', (tester) async {
      // An overflow fails the test by itself.
      await show(tester, PaperTheme.white, size: Size(width, 7000), scale: 1.6);
      expect(find.text('Oynat'), findsNothing);
      expect(find.byTooltip('Duraklat'), findsOneWidget, reason: 'the whole page is shown');
      for (final paragraph in tester.renderObjectList<RenderParagraph>(find.byType(RichText))) {
        final painter = TextPainter(
          text: paragraph.text,
          textDirection: TextDirection.ltr,
          textScaler: paragraph.textScaler,
        );
        painter.layout(maxWidth: paragraph.constraints.maxWidth);
        expect(paragraph.size.height, greaterThanOrEqualTo(painter.height - 0.5), reason: paragraph.text.toPlainText());
        expect(
          painter.minIntrinsicWidth,
          lessThanOrEqualTo(paragraph.constraints.maxWidth + 0.5),
          reason: 'a word of "${paragraph.text.toPlainText()}" is broken in two',
        );
        painter.dispose();
      }
    });
  }
}
