import 'dart:io';
import 'dart:ui' as ui;

import 'package:design_system/design_system.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:material_ui/material_ui.dart';

/// A test for the screens of a feature: on an ordinary phone, and on the smallest one with the largest text that the
/// interface follows.
void testOnPhones(String description, Future<void> Function(WidgetTester tester) body) {
  for (final (phone, size, textScale) in [
    ('a phone', const Size(390, 844), 1.0),
    (_smallest, const Size(320, 568), 1.6),
  ]) {
    testWidgets('$description, on $phone', (tester) async {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = size * 2;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await body(tester);
    });
  }
}

const _smallest = 'the smallest phone';

/// A phone as high as a long page, so that a list builds all of it.
void useLongPhone(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 4000);
  addTearDown(tester.view.reset);
}

/// Every screen has to pass this: on each paper the text can be read and nothing is too small to hit, and every button
/// has a name for a screen reader, which also knows what is not in the language of the interface. What does not fit fails a test by itself. `make screens` takes pictures of them.
Future<void> expectGoodScreen(WidgetTester tester, ProviderContainer container, String name) async {
  final semantics = tester.ensureSemantics();
  for (final paper in PaperTheme.values) {
    await container.read(preferencesStoreProvider).choose(Choice.theme, paper);
    // The choice comes back from the database, and then the paper changes its colour. Something on it may move forever.
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(Theme.of(tester.element(find.byType(Scaffold).last)).extension<AppColors>(), AppColors.forPaper(paper));
    if (const bool.fromEnvironment('SCREENS')) await _takePicture(tester, '${name}_${paper.name}');
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  }
  for (final paragraph in tester.renderObjectList<RenderParagraph>(find.byType(RichText))) {
    final words = TextPainter(text: paragraph.text, textDirection: TextDirection.ltr, textScaler: paragraph.textScaler)
      ..layout();
    expect(
      words.minIntrinsicWidth,
      lessThanOrEqualTo(paragraph.constraints.maxWidth + 0.5),
      reason: 'a word of "${paragraph.text.toPlainText()}" is broken in two',
    );
    // The typeface of the stories also shows numbers and the names of levels, which belong to no language.
    if (paragraph.text.style?.fontFamily?.endsWith(AppFonts.english) ?? false) {
      for (final said in paragraph.text.getSemanticsInformation()) {
        if (!said.text.contains(RegExp('[a-z]{2}'))) continue;
        expect(
          said.stringAttributes.whereType<LocaleStringAttribute>(),
          isNotEmpty,
          reason: 'a screen reader does not know the language of "${said.text}"',
        );
      }
    }
    words.dispose();
  }
  semantics.dispose();
}

Future<void> _takePicture(WidgetTester tester, String name) => tester.runAsync(() async {
  final phone = tester.testDescription.endsWith(_smallest) ? 'small' : 'phone';
  for (final element in find.byType(Image).evaluate()) {
    await precacheImage((element.widget as Image).image, element);
  }
  await tester.pump();
  final layer = tester.binding.renderViews.single.debugLayer! as OffsetLayer;
  final image = await layer.toImage(Offset.zero & tester.view.physicalSize);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  File('build/screens/${name}_$phone.png')
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(png!.buffer.asUint8List());
});
