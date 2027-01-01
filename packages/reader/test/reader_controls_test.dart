import 'package:design_system/design_system.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader/reader.dart';

import 'reader_view_test.dart' show strings;

void main() {
  /// The bar in a window as wide as asked, on a phone whose text is as large as asked.
  Future<void> pumpControls(
    WidgetTester tester,
    String name, {
    required double width,
    required double textScale,
    List<String> among = const [],
  }) async {
    tester.view.physicalSize = Size(width, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(AppColors.white),
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: app!,
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: ReaderControls(
              translationName: name,
              translationNames: among,
              translationIcon: Icons.translate_rounded,
              playing: false,
              labels: strings.controls,
              onTranslation: () {},
              onPrevious: () {},
              onPlayPause: () {},
              onNext: () {},
              onSettings: () {},
            ),
          ),
        ),
      ),
    );
  }

  RenderParagraph written(WidgetTester tester, String name) => tester.renderObject<RenderParagraph>(find.text(name));

  /// How large the letters of a text are on screen.
  double letters(RenderParagraph paragraph) => paragraph.textScaler.scale(paragraph.text.style!.fontSize!);

  /// The width of its longest word.
  double longestWord(RenderParagraph paragraph) {
    final painter = TextPainter(
      text: paragraph.text,
      textDirection: TextDirection.ltr,
      textScaler: paragraph.textScaler,
    )..layout();
    addTearDown(painter.dispose);
    return painter.minIntrinsicWidth;
  }

  testWidgets('the name of the translation mode grows with the text of the phone', (tester) async {
    await pumpControls(tester, 'Açık', width: 600, textScale: 1);
    final design = letters(written(tester, 'Açık'));
    expect(design, AppText.caption.fontSize);
    await pumpControls(tester, 'Açık', width: 600, textScale: 1.6);
    expect(letters(written(tester, 'Açık')), closeTo(design * 1.6, 0.01));
  });

  testWidgets('it grows as far as its place in the bar lets its longest word grow, and breaks no word', (tester) async {
    // The typeface of the tests is wide: at 620 the word fits as it is designed, and not at 1.6 times that.
    await pumpControls(tester, 'Çeviri dokununca', width: 620, textScale: 1);
    final room = written(tester, 'Çeviri dokununca').constraints.maxWidth;
    final designed = letters(written(tester, 'Çeviri dokununca'));
    final word = longestWord(written(tester, 'Çeviri dokununca'));
    expect(word, lessThan(room));
    expect(word * 1.6, greaterThan(room), reason: 'the place must be too small for the whole growth');

    await pumpControls(tester, 'Çeviri dokununca', width: 620, textScale: 1.6);
    final grown = written(tester, 'Çeviri dokununca');
    expect(letters(grown), greaterThan(designed));
    expect(letters(grown), lessThan(designed * 1.6));
    expect(grown.constraints.maxWidth, room);
    expect(longestWord(grown), lessThanOrEqualTo(room));
    expect(longestWord(grown), greaterThan(room * 0.97), reason: 'it takes the room that it has');
    expect(tester.takeException(), isNull);
  });

  testWidgets('where even the designed size has no room, it is made a little smaller and not broken', (tester) async {
    // On the narrowest phone a fifth of the bar is a hair less than the longest name needs.
    await pumpControls(tester, 'Dokununca', width: 620, textScale: 1);
    final designed = letters(written(tester, 'Dokununca'));
    final word = longestWord(written(tester, 'Dokununca'));
    final width = (word - 3 + 2 * Space.x1) * 5;
    for (final textScale in [1.0, 1.6]) {
      await pumpControls(tester, 'Dokununca', width: width, textScale: textScale);
      final name = written(tester, 'Dokununca');
      expect(name.constraints.maxWidth, lessThan(word), reason: 'the place must be too small');
      expect(longestWord(name), lessThanOrEqualTo(name.constraints.maxWidth), reason: 'at $textScale');
      expect(letters(name), inExclusiveRange(designed * 0.9, designed), reason: 'at $textScale');
    }
  });

  testWidgets('the bar does not move while the reader goes through the names', (tester) async {
    const names = ['Açık', 'Çeviri dokunuşla', 'Kapalı'];
    for (final (width, textScale) in [(320.0, 1.6), (620.0, 1.0), (620.0, 1.6)]) {
      final heights = <double>{};
      final sizes = <double>{};
      for (final name in names) {
        await pumpControls(tester, name, width: width, textScale: textScale, among: names);
        heights.add(tester.getSize(find.byType(ReaderControls)).height);
        sizes.add(letters(written(tester, name)));
      }
      expect(heights, hasLength(1), reason: '$width wide, text $textScale');
      expect(sizes, hasLength(1), reason: 'nor do its letters grow and shrink');
    }
  });

  testWidgets('it is not made so small that nobody reads it', (tester) async {
    await pumpControls(tester, 'Dokununca', width: 620, textScale: 1);
    final designed = letters(written(tester, 'Dokununca'));
    // The typeface of the tests is wide: here the word would have to be half as large.
    await pumpControls(tester, 'Dokununca', width: 320, textScale: 1.6);
    final name = written(tester, 'Dokununca');
    expect(longestWord(name), greaterThan(name.constraints.maxWidth));
    expect(letters(name), closeTo(designed * 0.8, 0.001));
  });
}
