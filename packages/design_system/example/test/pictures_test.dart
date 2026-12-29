@Tags(['pictures'])
library;

import 'package:design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:showcase/showcase.dart';

import 'show.dart';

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
}
