import 'package:design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// How a page is laid out follows from the size of its window alone.
void main() {
  PageLayout layout(double width, [double height = 900]) => PageLayout.forWindow(Size(width, height));

  test('a window is compact below 600, medium below 840 and expanded from there', () {
    expect(
      [
        for (final width in <double>[320, 599.9, 600, 839.9, 840, 1600]) layout(width).window,
      ],
      [
        WindowClass.compact,
        WindowClass.compact,
        WindowClass.medium,
        WindowClass.medium,
        WindowClass.expanded,
        WindowClass.expanded,
      ],
    );
  });

  test('the edge of a page grows with the window, and all of them are on the grid', () {
    expect(
      [
        for (final width in <double>[320, 359.9, 360, 599.9, 600, 840, 1366]) layout(width).gutter,
      ],
      [16, 16, 24, 24, 32, 32, 32],
    );
  });

  test('the tabs stand at the side unless the window is narrow or low', () {
    expect(layout(599.9).hasRail, isFalse);
    expect(layout(600).hasRail, isTrue);
    expect(layout(1180, 820).hasRail, isTrue);
    expect(layout(1180, 479.9).hasRail, isFalse);
    expect(layout(1180, 480).hasRail, isTrue);
  });

  test('a page is a column of at most 640 in the middle of its window', () {
    expect(PageLayout.column, 640);
    expect(
      [
        for (final width in <double>[320, 640, 1180]) (layout(width).marginStart, layout(width).marginEnd),
      ],
      [(0, 0), (0, 0), (270, 270)],
    );
    expect(layout(320).lineWidth, 320 - 2 * 16);
    expect(layout(390).lineWidth, 390 - 2 * 24);
    expect(layout(1180).lineWidth, 640 - 2 * 32);
    expect(layout(1180).margins, const EdgeInsetsDirectional.only(start: 270, end: 270));
  });

  test('what stands before a page takes from the margin, so that the column stays in the middle of the window', () {
    (double, double, double) columnIn(double window, double taken) {
      final page = PageLayout.forWindow(Size(window, 900), pageWidth: window - taken);
      // Where the column begins and ends in the window, and what is free after it.
      return (taken + page.marginStart, taken + page.marginStart + page.columnWidth, page.marginEnd);
    }

    // The same place as with nothing before it.
    expect(columnIn(1180, 80), (270, 910, 270));
    expect(columnIn(820, 80), (90, 730, 90));
    expect(columnIn(800, 80), (80, 720, 80));
    // No room in the middle: right after what stands before it, and what is free comes after it.
    expect(columnIn(760, 80), (80, 720, 40));
    expect(columnIn(720, 80), (80, 720, 0));
    // No room for the whole column: as wide as the room.
    expect(columnIn(600, 80), (80, 600, 0));
    // Wider tabs, as with large letters.
    expect(columnIn(1180, 130), (270, 910, 270));
    expect(columnIn(820, 130), (130, 770, 50));
  });

  test('the room of a page is the window unless something stands before it', () {
    expect(layout(1180).pageWidth, 1180);
    final beside = PageLayout.forWindow(const Size(700, 900), pageWidth: 620);
    expect((beside.pageWidth, beside.columnWidth, beside.lineWidth), (620, 620, 620 - 2 * 32));
    // The window decides the kind, not what is left of it.
    expect((beside.window, beside.gutter), (WindowClass.medium, 32));
  });

  testWidgets('a page below a PageArea is told its room', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1180, 820);
    addTearDown(tester.view.reset);
    late PageLayout inside;
    late PageLayout outside;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            outside = PageLayout.of(context);
            return PageArea(
              width: 1100,
              child: Builder(
                builder: (context) {
                  inside = PageLayout.of(context);
                  return const SizedBox();
                },
              ),
            );
          },
        ),
      ),
    );
    expect((outside.pageWidth, outside.marginStart, outside.marginEnd), (1180, 270, 270));
    expect((inside.pageWidth, inside.marginStart, inside.marginEnd), (1100, 190, 270));
  });

  group('the measures', () {
    test('every space is a multiple of four, and is named after how many', () {
      const spaces = {
        1: Space.x1,
        2: Space.x2,
        3: Space.x3,
        4: Space.x4,
        5: Space.x5,
        6: Space.x6,
        8: Space.x8,
        10: Space.x10,
        12: Space.x12,
        14: Space.x14,
        16: Space.x16,
      };
      for (final MapEntry(key: times, value: space) in spaces.entries) {
        expect(space, times * Space.unit, reason: 'x$times');
      }
      expect(Space.unit, 4);
      for (final role in [Space.betweenSentences, Space.betweenParagraphs, Space.beforeTranslation]) {
        expect(spaces.values, contains(role));
      }
      expect(Space.betweenParagraphs, 2 * Space.betweenSentences);
    });

    test('every corner is of the scale of Material 3', () {
      const scale = [Radii.xs, Radii.sm, Radii.md, Radii.lg, Radii.xl];
      expect(scale, [4, 8, 12, 16, 28]);
      for (final role in [Radii.marker, Radii.chip, Radii.control, Radii.bubble, Radii.sheet]) {
        expect(scale, contains(role));
      }
      expect(Radii.pill, Radii.full);
    });

    test('what is touched is on the grid of eight and never smaller than a finger', () {
      for (final size in [Sizes.tapTarget, Sizes.control, Sizes.listRow, Sizes.rail]) {
        expect(size % 8, 0);
        expect(size, greaterThanOrEqualTo(kMinInteractiveDimension));
      }
    });
  });
}
