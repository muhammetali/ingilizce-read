import 'package:design_system/design_system.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'show.dart';

void main() {
  for (final width in [320.0, 390.0]) {
    testWidgets('nothing is cut off at the largest text size on a phone $width wide', (tester) async {
      // An overflow fails the test by itself.
      await show(tester, PaperTheme.white, width: width, scale: AppText.largestScale);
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
