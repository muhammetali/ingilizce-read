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

  test('a page that is looked over has two columns where either is as wide as the page of a phone', () {
    PageLayout beside(double window, [double taken = 80]) =>
        PageLayout.forWindow(Size(window, 900), pageWidth: window - taken);

    expect(PageLayout.spread, 2 * PageLayout.column);
    expect(beside(919.9).hasSpread, isFalse);
    expect(beside(920).hasSpread, isTrue);
    expect(layout(839.9).hasSpread, isFalse);
    expect(layout(840).hasSpread, isTrue);
    // Without the room for two it is the column, in its place.
    expect((beside(820).spreadWidth, beside(820).spreadMargins), (640, beside(820).margins));
    // The two fill the room beside the tabs ...
    expect((beside(1180).spreadWidth, beside(1180).spreadMargins), (1100, EdgeInsetsDirectional.zero));
    // ... and stand in the middle of a window that is wider than both.
    expect(
      (beside(1600).spreadWidth, beside(1600).spreadMargins),
      (1280, const EdgeInsetsDirectional.only(start: 80, end: 160)),
    );
  });

  group('two parts of a page', () {
    Future<void> show(
      WidgetTester tester,
      double width, {
      required Widget first,
      Widget? second,
      double gap = 0,
    }) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [Facing(first: first, second: second, gap: gap)],
            ),
          ),
        ),
      );
    }

    testWidgets('stand side by side as two halves, their tops in one line, where there is room for two columns', (
      tester,
    ) async {
      await show(
        tester,
        1000,
        first: const Text('first'),
        second: const SizedBox(height: 90, child: Text('second')),
      );
      expect(tester.getTopLeft(find.text('first')), Offset.zero);
      expect(tester.getTopLeft(find.text('second')), const Offset(500, 0));
      expect(tester.getSize(find.byType(Facing)), const Size(1000, 90));
    });

    testWidgets('lie one below the other, in the same order, in a room for one column', (tester) async {
      await show(
        tester,
        839,
        first: const SizedBox(height: 40, child: Text('first')),
        second: const Text('second'),
      );
      expect(tester.getTopLeft(find.text('first')), Offset.zero);
      expect(tester.getTopLeft(find.text('second')), const Offset(0, 40));
    });

    testWidgets('keep the space that is asked for between them only where one lies below the other', (tester) async {
      const first = SizedBox(height: 40, child: Text('first'));
      await show(tester, 839, first: first, second: const Text('second'), gap: 24);
      expect(tester.getTopLeft(find.text('second')), const Offset(0, 40 + 24));
      await show(tester, 839, first: first, gap: 24);
      expect(tester.getSize(find.byType(Facing)).height, 40);
      await show(tester, 1000, first: first, second: const Text('second'), gap: 24);
      expect(tester.getTopLeft(find.text('second')), const Offset(500, 0));
    });

    testWidgets('are each told that their half is the room of their page', (tester) async {
      final rooms = <String, PageLayout>{};
      Widget part(String name) => Builder(
        builder: (context) {
          rooms[name] = PageLayout.of(context);
          return const SizedBox(height: 10);
        },
      );
      await show(tester, 1000, first: part('first'), second: part('second'));
      for (final room in rooms.values) {
        expect((room.pageWidth, room.columnWidth, room.margins), (500, 500, EdgeInsetsDirectional.zero));
        expect((room.gutter, room.lineWidth, room.hasSpread), (32, 500 - 2 * 32, false));
      }
      expect(rooms.keys, ['first', 'second']);
    });

    testWidgets('leave the second half free when there is nothing for it', (tester) async {
      await show(tester, 1000, first: const SizedBox(height: 10, child: Text('first')));
      expect(tester.getSize(find.text('first')).width, 500);
      expect(tester.getSize(find.byType(Facing)), const Size(1000, 10));
    });

    testWidgets('are read one after the other by a screen reader, however high they are', (tester) async {
      final semantics = tester.ensureSemantics();
      await show(
        tester,
        1000,
        first: const Column(children: [Text('one'), SizedBox(height: 200), Text('two')]),
        second: const Column(children: [SizedBox(height: 100), Text('three'), SizedBox(height: 200), Text('four')]),
      );
      expect(tester.semantics.simulatedAccessibilityTraversal().map((node) => node.label), [
        'one',
        'two',
        'three',
        'four',
      ]);
      semantics.dispose();
    });
  });

  group('a page under its title', () {
    Future<void> show(WidgetTester tester, double width, {required bool wide, bool hasAction = true}) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TitledPage(
              title: 'Title',
              wide: wide,
              action: hasAction ? const SizedBox.square(dimension: 48, child: Placeholder()) : null,
              children: const [
                SizedBox(height: 20, child: Text('line')),
                Facing(first: Text('first'), second: Text('second')),
              ],
            ),
          ),
        ),
      );
    }

    testWidgets('has its title at the same height with an action beside it and without one', (tester) async {
      await show(tester, 390, wide: false);
      final beside = tester.getRect(find.text('Title'));
      final first = tester.getTopLeft(find.text('line')).dy;
      await show(tester, 390, wide: false, hasAction: false);
      expect(tester.getRect(find.text('Title')).top, beside.top);
      expect(tester.getTopLeft(find.text('line')).dy, first);
    });

    testWidgets('takes two columns where it is one to look over and the window has the room', (tester) async {
      await show(tester, 1180, wide: true);
      // The title begins the first column and its action ends the second.
      expect(tester.getTopLeft(find.text('Title')).dx, 32);
      expect(tester.getTopRight(find.byType(Placeholder)).dx, 1180 - 32);
      // What is no half reaches over both.
      expect((tester.getTopLeft(find.text('line')).dx, tester.getSize(find.text('line')).width), (0, 1180));
      expect(tester.getTopLeft(find.text('first')).dx, 0);
      expect(tester.getTopLeft(find.text('second')).dx, 590);
    });

    testWidgets('stays a column in the middle where it is one to read, in the same window', (tester) async {
      await show(tester, 1180, wide: false);
      expect(tester.getTopLeft(find.text('Title')).dx, 270 + 32);
      expect(tester.getTopRight(find.byType(Placeholder)).dx, 910 - 32);
      expect(tester.getTopLeft(find.text('first')).dx, 270);
      expect(tester.getTopLeft(find.text('second')).dx, 270);
    });

    testWidgets('is a column as well where it would take two but the window has room for one', (tester) async {
      await show(tester, 820, wide: true);
      expect(tester.getTopLeft(find.text('Title')).dx, 90 + 32);
      expect(tester.getTopLeft(find.text('first')).dx, 90);
      expect(tester.getTopLeft(find.text('second')).dx, 90);
    });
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
      for (final role in [Radii.chip, Radii.control, Radii.bubble, Radii.sheet]) {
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
