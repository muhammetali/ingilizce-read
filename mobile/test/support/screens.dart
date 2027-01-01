import 'dart:io';
import 'dart:ui' as ui;

import 'package:design_system/design_system.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:material_ui/material_ui.dart';

/// A test for the screens of a feature, once in every kind of window: on an ordinary phone, on the smallest one with
/// the largest text that the interface follows, and on a tablet both ways, which unlike a phone can lie on its side.
/// A page of two columns ([isWide]) is also seen where they are as narrow as they get, with the largest text.
void testOnPhones(String description, Future<void> Function(WidgetTester tester) body, {bool isWide = false}) {
  for (final (phone, size, textScale) in [
    ('a phone', const Size(390, 844), 1.0),
    (_smallest, const Size(320, 568), 1.6),
    (_upright, const Size(820, 1180), 1.0),
    (_tablet, const Size(1180, 820), 1.0),
    // With text that large the tabs at the side take more than their usual width.
    if (isWide) (_narrowest, const Size(960, 1180), 1.6),
  ]) {
    testWidgets('$description, on $phone', (tester) async {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = size * 2;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await body(tester);
      if (phone == _narrowest) {
        // Otherwise this window would show one column, and nothing would have been seen.
        final layout = PageLayout.of(tester.element(find.byType(TitledPage)));
        expect(layout.hasSpread, isTrue, reason: 'the page is ${layout.pageWidth} wide');
        expect(layout.pageWidth, lessThan(Breakpoints.expanded + Space.x6));
      }
    });
  }
}

const _smallest = 'the smallest phone';
const _upright = 'a tablet held upright';
const _tablet = 'a tablet on its side';
const _narrowest = 'the narrowest window with two columns';

/// The tabs, wherever the window has them: at its bottom or at its side.
final tabs = find.byWidgetPredicate((widget) => widget is NavigationBar || widget is NavigationRail);

/// A phone as high as a long page, so that a list builds all of it.
void useLongPhone(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 4000);
  addTearDown(tester.view.reset);
}

/// A tablet that lies on its side: a window with room for two columns beside the tabs.
void useTabletOnItsSide(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1180, 820);
  addTearDown(tester.view.reset);
}

/// Every screen has to pass this: on each paper the text can be read and nothing is too small to hit, and every button
/// has a name for a screen reader, which also knows what is not in the language of the interface. In a wide window
/// everything is in the column in the middle of the room that its page has: beside the tabs, or the whole window for
/// what lies over them. On a page of two columns everything is in one of the two. What does not fit fails a test by
/// itself. `make screens` takes pictures of them.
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
  final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
  // That page is Flutter's own.
  final hasColumn = find.byType(LicensePage).evaluate().isEmpty;
  // An icon is a text as well.
  for (final element in find.byType(RichText).evaluate()) {
    final paragraph = element.renderObject! as RenderParagraph;
    final place = MatrixUtils.transformRect(paragraph.getTransformTo(null), Offset.zero & paragraph.size);
    final room = _roomOf(element, screen);
    final layout = PageLayout.forWindow(screen, pageWidth: room.width);
    final hasTwo = layout.hasSpread && (element.findAncestorWidgetOfExactType<TitledPage>()?.wide ?? false);
    final margins = hasTwo ? layout.spreadMargins : layout.margins;
    final column = Rect.fromLTRB(room.left + margins.start, room.top, room.right - margins.end, room.bottom);
    expect(
      !hasColumn || _isTab(element) || (place.left >= column.left && place.right <= column.right),
      isTrue,
      reason: '"${paragraph.text.toPlainText()}" at $place is not in the column $column',
    );
    expect(
      !hasTwo || place.right <= column.center.dx || place.left >= column.center.dx,
      isTrue,
      reason: '"${paragraph.text.toPlainText()}" at $place lies across the two columns of $column',
    );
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

/// The room of the page that [element] is on: beside the tabs where they stand at the side, otherwise the window.
Rect _roomOf(Element element, Size screen) {
  Element? area;
  element.visitAncestorElements((ancestor) {
    if (ancestor.widget is! PageArea) return true;
    area = ancestor;
    return false;
  });
  final box = area?.renderObject as RenderBox?;
  return box == null ? Offset.zero & screen : box.localToGlobal(Offset.zero) & box.size;
}

/// The tabs at the side of a wide window are outside every page.
bool _isTab(Element element) => element.findAncestorWidgetOfExactType<NavigationRail>() != null;

Future<void> _takePicture(WidgetTester tester, String name) => tester.runAsync(() async {
  final phone = switch (tester.testDescription) {
    final test when test.endsWith(_smallest) => 'small',
    final test when test.endsWith(_upright) => 'upright',
    final test when test.endsWith(_tablet) => 'tablet',
    final test when test.endsWith(_narrowest) => 'spread',
    _ => 'phone',
  };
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
