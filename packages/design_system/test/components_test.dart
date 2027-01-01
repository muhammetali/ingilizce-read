import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' show Tristate;

import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget page(Widget child, {PaperTheme paper = PaperTheme.white, bool reduceMotion = false}) => MaterialApp(
  theme: buildAppTheme(AppColors.forPaper(paper)),
  builder: (context, app) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
    child: app!,
  ),
  home: Scaffold(
    body: Align(alignment: Alignment.topLeft, child: child),
  ),
);

StoryRow row(StoryStatus status, {ReadMark? read, VoidCallback? onTap, VoidCallback? onLongPress}) => StoryRow(
  order: 1,
  title: 'The Wrong Bus',
  titleSupport: 'Yanlış otobüs',
  info: '4 dakika, 86 kelime',
  status: status,
  read: read,
  onTap: onTap ?? () {},
  onLongPress: onLongPress,
  longPressHint: 'Seçenekler',
);

void main() {
  group('the language being learned', () {
    Future<List<(String, String)>> said(
      WidgetTester tester,
      Widget child, {
      Locale? locale = const Locale('en'),
    }) async {
      final semantics = tester.ensureSemantics();
      final key = GlobalKey();
      await tester.pumpWidget(
        LearnedLanguage(
          locale: locale,
          child: page(MergeSemantics(key: key, child: child)),
        ),
      );
      final parts = partsInOtherLanguages(tester.getSemantics(find.byKey(key)).getSemanticsData().attributedLabel);
      semantics.dispose();
      return parts;
    }

    testWidgets('is told to a screen reader for the text, not for what is around it', (tester) async {
      final style = AppText.body;
      expect(await said(tester, LearnedText('get', style: style)), [('en', 'get')]);
      // The word can be found in the words around it as well.
      String around(String text) => 'iş: $text, isim';
      expect(await said(tester, LearnedText('i', style: style, around: around)), [('en', 'i')]);
      expect(find.text('iş: i, isim'), findsOneWidget);
      expect(await said(tester, LearnedText('get', style: style), locale: null), isEmpty);
    });

    testWidgets('is told in a label as well', (tester) async {
      late AttributedString label;
      await said(
        tester,
        Builder(
          builder: (context) {
            label = learnedLabel(context, 'in', around: (text) => 'işaretli: $text.');
            return const SizedBox();
          },
        ),
      );
      expect(label.string, 'işaretli: in.');
      final range = label.attributes.single.range;
      expect((range.start, range.end), (10, 12));
    });

    testWidgets('is told by every component that shows it', (tester) async {
      const title = 'The Wrong Bus';
      for (final (component, expected) in [
        (row(const StoryReady()), title),
        (
          row(
            const StoryReady(),
            read: const ReadMark(label: 'Okundu', marker: MarkerColor.yellow),
          ),
          title,
        ),
        (
          const UnitHeader(
            title: title,
            titleSupport: 'Yanlış otobüs',
            progress: 0,
            progressLabel: 'Okunmadı',
            marker: MarkerColor.yellow,
          ),
          title,
        ),
        (ChoiceOption(text: title, english: true, onPressed: () {}), title),
        (ChoiceOption(text: 'bilet', onPressed: () {}), null),
        (const Disclosure(title: title, english: true, child: SizedBox()), title),
        (const Disclosure(title: 'Neden?', child: SizedBox()), null),
      ]) {
        expect(await said(tester, component), [if (expected != null) ('en', expected)], reason: '$component');
      }
    });
  });

  group('on a wide screen', () {
    const column = Rect.fromLTRB(270, 0, 910, 820);
    void useTablet(WidgetTester tester) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1180, 820);
      addTearDown(tester.view.reset);
    }

    final lines = [for (var i = 0; i < 40; i++) SizedBox(height: Sizes.listRow, child: Text('$i'))];
    for (final (name, child) in [
      ('a page with a title', TitledPage(title: 'Kütüphane', children: lines)),
      ('a page with a task', TaskPage(bar: const Text('bar'), footer: const Text('footer'), children: lines)),
    ]) {
      testWidgets('$name is a column that can be scrolled beside it as well', (tester) async {
        useTablet(tester);
        await tester.pumpWidget(page(child));
        for (final text in find.byType(Text).evaluate()) {
          final place = tester.getRect(find.byWidget(text.widget));
          expect(place.left, greaterThanOrEqualTo(column.left), reason: '$text');
          expect(place.right, lessThanOrEqualTo(column.right), reason: '$text');
        }
        final before = tester.getTopLeft(find.text('3')).dy;
        await tester.dragFrom(const Offset(40, 400), const Offset(0, -100));
        await tester.pump();
        expect(tester.getTopLeft(find.text('3')).dy, lessThan(before));
      });
    }

    testWidgets('a toast is as wide as the column', (tester) async {
      useTablet(tester);
      await tester.pumpWidget(
        page(
          Builder(
            builder: (context) => AppButton(label: 'say', onPressed: () => showAppToast(context, 'said')),
          ),
        ),
      );
      await tester.tap(find.text('say'));
      await tester.pumpAndSettle();
      final toast = tester.getRect(find.ancestor(of: find.text('said'), matching: find.byType(Material)).first);
      expect((toast.left, toast.right), (column.left + Space.x4, column.right - Space.x4));
    });
  });

  group('TabFrame', () {
    // Short ones: the letters of a test are as wide as they are high.
    const names = ['Kitap', 'Kart', 'Yol'];
    const phone = Size(390, 844);
    const upright = Size(820, 1180);
    const onItsSide = Size(1180, 820);
    final bar = find.byType(NavigationBar);
    final rail = find.byType(NavigationRail);

    void useWindow(WidgetTester tester, Size size) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
    }

    Widget frame({int selected = 0, ValueChanged<int>? onSelected, Widget? child, double textScale = 1}) => MaterialApp(
      theme: buildAppTheme(AppColors.white),
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: app!,
      ),
      home: TabFrame(
        tabs: [for (final name in names) (icon: Icons.menu_book_rounded, label: name)],
        selected: selected,
        onSelected: onSelected ?? (_) {},
        child: child ?? const SizedBox.expand(),
      ),
    );

    /// The room that the page inside the frame is told it has.
    Future<double> roomIn(WidgetTester tester, {double textScale = 1}) async {
      late double room;
      await tester.pumpWidget(
        frame(
          textScale: textScale,
          child: Builder(
            builder: (context) {
              room = PageLayout.of(context).pageWidth;
              return const SizedBox.expand();
            },
          ),
        ),
      );
      return room;
    }

    testWidgets('has its tabs at the bottom of a phone and of a low window, and the page has the whole width', (
      tester,
    ) async {
      for (final window in [phone, const Size(320, 568), const Size(599, 900), const Size(900, 479)]) {
        useWindow(tester, window);
        expect(await roomIn(tester), window.width, reason: '$window');
        expect(bar, findsOneWidget, reason: '$window');
        expect(rail, findsNothing, reason: '$window');
        expect(tester.getRect(bar).bottom, window.height);
      }
    });

    testWidgets('has its tabs at the side of any other window, and the page has the room beside them', (tester) async {
      for (final window in [const Size(600, 900), upright, onItsSide, const Size(900, 480)]) {
        useWindow(tester, window);
        final room = await roomIn(tester);
        expect(bar, findsNothing, reason: '$window');
        final place = tester.getRect(rail);
        // It starts as far from the top as a page does, and reaches the bottom.
        expect((place.left, place.width), (0, Sizes.rail), reason: '$window');
        expect((place.top, place.bottom), (Space.x6, window.height), reason: '$window');
        expect(room, window.width - Sizes.rail, reason: '$window');
      }
    });

    for (final window in [phone, onItsSide]) {
      testWidgets('a tab leads to its page; the open one is said and shown without a colour, in a window of $window', (
        tester,
      ) async {
        useWindow(tester, window);
        final chosen = <int>[];
        await tester.pumpWidget(frame(selected: 1, onSelected: chosen.add));
        for (final name in names) {
          await tester.tap(find.text(name));
        }
        expect(chosen, [0, 1, 2]);
        TextStyle styleOf(String name) => tester.renderObject<RenderParagraph>(find.text(name)).text.style!;
        expect((styleOf('Kart').color, styleOf('Kart').fontWeight), (AppColors.white.ink, FontWeight.w600));
        expect((styleOf('Kitap').color, styleOf('Kitap').fontWeight), (AppColors.white.pencil, FontWeight.w500));
        bool selected(String name) =>
            tester.getSemantics(find.text(name)).getSemanticsData().flagsCollection.isSelected == Tristate.isTrue;
        expect([for (final name in names) selected(name)], [false, true, false]);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      });
    }

    testWidgets('the tabs at the side make room for large letters and break no word', (tester) async {
      useWindow(tester, onItsSide);
      final room = await roomIn(tester, textScale: AppText.largestScale);
      final width = tester.getSize(rail).width;
      expect(width, greaterThanOrEqualTo(Sizes.rail));
      expect(room, onItsSide.width - width);
      for (final name in names) {
        final label = tester.renderObject<RenderParagraph>(find.text(name));
        expect(label.getMaxIntrinsicWidth(double.infinity), lessThanOrEqualTo(label.size.width + 0.5), reason: name);
      }
    });

    testWidgets('a toast of a page beside the tabs is as wide as the column of that page', (tester) async {
      useWindow(tester, onItsSide);
      await tester.pumpWidget(
        frame(
          child: Builder(
            builder: (context) => Center(
              child: AppButton(label: 'say', onPressed: () => showAppToast(context, 'said')),
            ),
          ),
        ),
      );
      await tester.tap(find.text('say'));
      await tester.pumpAndSettle();
      final toast = tester.getRect(find.ancestor(of: find.text('said'), matching: find.byType(Material)).first);
      // The column of the page is in the middle of the window, and the message is in that column.
      final margin = (onItsSide.width - PageLayout.column) / 2;
      expect((toast.left, toast.right), (margin + Space.x4, onItsSide.width - margin - Space.x4));
    });

    testWidgets('the page keeps what it knows when the window becomes wide or narrow', (tester) async {
      useWindow(tester, phone);
      await tester.pumpWidget(frame(child: const TextField()));
      await tester.enterText(find.byType(TextField), 'kept');
      final page = tester.state(find.byType(TextField));
      for (final window in [onItsSide, phone, upright]) {
        tester.view.physicalSize = window;
        await tester.pumpWidget(frame(child: const TextField()));
        expect(tester.state(find.byType(TextField)), same(page), reason: '$window');
        expect(find.text('kept'), findsOneWidget);
      }
    });
  });

  testWidgets('LevelChip is as high as the grid says, with its code in the middle, and grows with the letters', (
    tester,
  ) async {
    await tester.pumpWidget(page(const LevelChip(code: 'A1')));
    final chip = tester.getRect(find.byType(LevelChip));
    final code = tester.getRect(find.text('A1'));
    expect(chip.height, Sizes.chip);
    expect(code.center.dy, chip.center.dy);
    expect((code.left - chip.left, chip.right - code.right), (Space.x2, Space.x2));
    await tester.pumpWidget(
      page(
        const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(AppText.largestScale)),
          child: LevelChip(code: 'A1'),
        ),
      ),
    );
    expect(tester.getSize(find.byType(LevelChip)).height, tester.getSize(find.text('A1')).height);
    expect(tester.getSize(find.text('A1')).height, greaterThan(Sizes.chip));
  });

  group('TitledPage', () {
    Widget titled({RefreshCallback? onRefresh}) =>
        page(TitledPage(title: 'Kütüphane', onRefresh: onRefresh, children: const [Text('one')]));

    testWidgets('can be pulled down even when it is short, and waits for the end', (tester) async {
      final done = Completer<void>();
      var pulled = 0;
      await tester.pumpWidget(
        titled(
          onRefresh: () {
            pulled++;
            return done.future;
          },
        ),
      );
      await tester.fling(find.text('one'), const Offset(0, 400), 1000);
      // The indicator first moves to its place.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(pulled, 1);
      expect(find.byType(RefreshProgressIndicator), findsOneWidget);
      done.complete();
      await tester.pumpAndSettle();
      expect(find.byType(RefreshProgressIndicator), findsNothing);
    });

    testWidgets('has room for an action beside its title', (tester) async {
      await tester.pumpWidget(page(const TitledPage(title: 'Kütüphane', action: Text('A1'), children: [])));
      expect(tester.getCenter(find.text('A1')).dy, tester.getCenter(find.text('Kütüphane')).dy);
      final width = tester.getSize(find.byType(TitledPage)).width;
      final gutter = tester.element(find.byType(TitledPage)).gutter;
      expect(tester.getTopRight(find.text('A1')).dx, width - (width - PageLayout.column) / 2 - gutter);
    });

    testWidgets('keeps the way back in its corner while the page scrolls', (tester) async {
      var back = 0;
      await tester.pumpWidget(
        page(
          TitledPage(
            title: 'Ayarlar',
            back: BackArrow(label: 'Geri', onPressed: () => back++),
            children: const [SizedBox(height: 2000)],
          ),
        ),
      );
      final corner = tester.getRect(find.byTooltip('Geri'));
      expect(corner.bottom, lessThanOrEqualTo(tester.getRect(find.text('Ayarlar')).top));
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pump();
      expect(tester.getRect(find.byTooltip('Geri')), corner);
      await tester.tap(find.byTooltip('Geri'));
      expect(back, 1);
    });

    testWidgets('has nothing to pull when nothing can be refreshed', (tester) async {
      await tester.pumpWidget(titled());
      expect(find.byType(RefreshIndicator), findsNothing);
    });
  });

  // Navy does not get darker to the eye, so on the light papers the layer is a light one.
  for (final paper in PaperTheme.values) {
    testWidgets('a filled control answers a press with the layer of ${paper.name} paper', (tester) async {
      final colors = AppColors.forPaper(paper);
      await tester.pumpWidget(
        page(
          paper: paper,
          Column(
            children: [
              AppButton(label: 'Başla', onPressed: () {}),
              PlayButton(label: 'Dinle', onPressed: () {}),
            ],
          ),
        ),
      );
      for (final control in [AppButton, PlayButton]) {
        final ink = tester.widget<InkWell>(find.descendant(of: find.byType(control), matching: find.byType(InkWell)));
        expect(ink.overlayColor!.resolve({WidgetState.pressed}), colors.pressed, reason: '$control');
      }
    });
  }

  group('AppButton', () {
    testWidgets('a busy button keeps its size, does nothing and says what it does', (tester) async {
      var pressed = 0;
      Widget button(String? busy) => page(AppButton(label: 'İndir', busyLabel: busy, onPressed: () => pressed++));
      await tester.pumpWidget(button(null));
      final size = tester.getSize(find.byType(AppButton));
      await tester.tap(find.byType(AppButton));
      expect(pressed, 1);

      await tester.pumpWidget(button('İndiriliyor'));
      expect(tester.getSize(find.byType(AppButton)), size);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(AppButton));
      expect(pressed, 1);
      expect(find.bySemanticsLabel('İndiriliyor'), findsOneWidget);
      expect(find.bySemanticsLabel('İndir'), findsNothing);
    });

    testWidgets('is easy to hit', (tester) async {
      await tester.pumpWidget(page(AppButton(label: 'İ', kind: AppButtonKind.text, onPressed: () {})));
      final size = tester.getSize(find.byType(AppButton));
      expect(size.width, greaterThanOrEqualTo(Sizes.tapTarget));
      expect(size.height, greaterThanOrEqualTo(Sizes.tapTarget));
    });
  });

  group('MarkerStroke', () {
    const text = 'The Wrong Bus';
    Widget stroke(
      double progress, {
      bool drawIn = false,
      bool reduceMotion = false,
      double width = 400,
      TextRange? range,
      MarkerForm form = MarkerForm.over,
      double textScale = 1,
    }) => page(
      SizedBox(
        width: width,
        child: MarkerStroke(
          text: text,
          style: AppText.storyTitle.apply(fontSizeFactor: textScale),
          marker: MarkerColor.yellow,
          form: form,
          range: range,
          progress: progress,
          drawIn: drawIn,
        ),
      ),
      reduceMotion: reduceMotion,
    );
    // The widget directly below MarkerStroke's animation is the one that paints.
    final painted = find.ancestor(of: find.text(text, findRichText: true), matching: find.byType(MarkerStroke));

    /// How far the stroke reaches past the letters, both ends together: its room beside them and its slant.
    double past(Rect stroke) {
      final lean = stroke.height * Sizes.markerSlant / 2;
      return 2 * max(Sizes.markerBeside, lean) + 2 * lean;
    }

    Path pathOf(WidgetTester tester) {
      late Path path;
      expect(
        tester.renderObject(painted),
        paints..something((method, arguments) {
          if (method != #drawPath) return false;
          path = arguments.first! as Path;
          return true;
        }),
      );
      return path;
    }

    testWidgets('marks the whole text at once, without a movement', (tester) async {
      await tester.pumpWidget(stroke(1));
      final bounds = pathOf(tester).getBounds();
      await tester.pump(const Duration(seconds: 1));
      expect(pathOf(tester).getBounds(), bounds);
      expect(bounds.width, greaterThan(100));
    });

    testWidgets('marks a part of it', (tester) async {
      await tester.pumpWidget(stroke(1));
      final whole = pathOf(tester).getBounds();
      await tester.pumpWidget(stroke(0.5));
      await tester.pump(const Duration(seconds: 1));
      final half = pathOf(tester).getBounds();
      expect(half.left, whole.left);
      expect(half.width - past(whole), closeTo((whole.width - past(whole)) / 2, 0.5));
    });

    testWidgets('marks a word of it, and another one after that', (tester) async {
      await tester.pumpWidget(stroke(1));
      final whole = pathOf(tester).getBounds();
      await tester.pumpWidget(stroke(1, range: const TextRange(start: 4, end: 9)));
      final wrong = pathOf(tester).getBounds();
      await tester.pumpWidget(stroke(1, range: const TextRange(start: 10, end: 13)));
      final bus = pathOf(tester).getBounds();
      expect(wrong.left, greaterThan(whole.left));
      expect(bus.left, greaterThan(wrong.right - past(whole)));
      expect(bus.right, closeTo(whole.right, 0.5));
    });

    test('has the slanted ends of the stroke in the sign of the app', () {
      // The upper edge from the left, then the lower one from the right.
      final [x1, y1, x2, x3, y2, x4] = RegExp(r'd="M(\d+) (\d+) H(\d+) L(\d+) (\d+) H(\d+) Z"')
          .firstMatch(File('brand/icon-mark.svg').readAsStringSync())!
          .groups([1, 2, 3, 4, 5, 6])
          .map((number) => double.parse(number!))
          .toList();
      expect(x2 - x3, x1 - x4, reason: 'both ends lean alike');
      expect(Sizes.markerSlant, (x2 - x3) / (y2 - y1));

      const letters = Rect.fromLTWH(100, 50, 80, 20);
      final stroke = markerAround(letters);
      final bounds = stroke.getBounds();
      expect(bounds.center, letters.center);
      expect(bounds.height, letters.height + 2 * Sizes.markerAbove);
      expect(bounds.width, letters.width + 2 * Sizes.markerBeside + bounds.height * Sizes.markerSlant);
      // The upper edge is further to the right than the lower one.
      const inside = Offset(0.5, 0.5);
      expect(stroke.contains(bounds.topRight + Offset(-inside.dx, inside.dy)), isTrue);
      expect(stroke.contains(bounds.bottomLeft + Offset(inside.dx, -inside.dy)), isTrue);
      expect(stroke.contains(bounds.topLeft + inside), isFalse);
      expect(stroke.contains(bounds.bottomRight - inside), isFalse);
    });

    test('covers every letter, however large they are', () {
      for (final height in [14.0, 20.0, 32.0, 44.0, 80.0]) {
        final letters = Rect.fromLTWH(100, 50, 60, height);
        final stroke = markerAround(letters);
        for (final corner in [letters.topLeft, letters.topRight, letters.bottomLeft, letters.bottomRight]) {
          final justInside = corner + (letters.center - corner) / letters.longestSide * 0.1;
          expect(stroke.contains(justInside), isTrue, reason: 'letters that are $height high');
        }
      }
    });

    testWidgets('marks every line of a long text', (tester) async {
      await tester.pumpWidget(stroke(1, width: 120));
      final path = pathOf(tester);
      final paragraph = tester.getRect(find.text(text, findRichText: true));
      expect(path.getBounds().height, greaterThan(paragraph.height - 8));
      expect(paragraph.height, greaterThan(40), reason: 'the text has more than one line');
    });

    testWidgets('lies under the letters of what is finished, and grows with them', (tester) async {
      for (final textScale in [1.0, AppText.largestScale]) {
        await tester.pumpWidget(stroke(1, form: MarkerForm.under, textScale: textScale));
        final path = pathOf(tester);
        final bounds = path.getBounds();
        final paragraph = tester.renderObject<RenderParagraph>(find.text(text, findRichText: true));
        final letters = TextPainter(text: paragraph.text, textDirection: TextDirection.ltr)..layout();
        final baseline = letters.computeDistanceToActualBaseline(TextBaseline.alphabetic);
        letters.dispose();
        final line = tester.getRect(find.text(text, findRichText: true));
        // The letters stand on the stroke: nothing of it is behind them, and it does not leave the line.
        expect(bounds.top, greaterThanOrEqualTo(baseline - 0.5), reason: 'text $textScale times as large');
        expect(bounds.bottom, lessThanOrEqualTo(line.height));
        expect(bounds.height, inInclusiveRange(3 * textScale, 8 * textScale));
        // It is as long as the text, but for the slant of its ends.
        expect(bounds.left, closeTo(0, 1.5));
        const inside = Offset(0.2, 0.2);
        expect(path.contains(bounds.topLeft + inside), isFalse);
        expect(path.contains(bounds.bottomLeft + Offset(inside.dx, -inside.dy)), isTrue);
      }
    });

    testWidgets('has its full colour under the letters, also at night', (tester) async {
      for (final paper in PaperTheme.values) {
        await tester.pumpWidget(
          page(
            MarkerStroke(text: text, style: AppText.storyTitle, marker: MarkerColor.yellow, form: MarkerForm.under),
            paper: paper,
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        expect(tester.renderObject(painted), paints..path(color: MarkerColor.yellow.color), reason: paper.name);
      }
    });

    testWidgets('lies under every line of a long text', (tester) async {
      await tester.pumpWidget(stroke(1, width: 120, form: MarkerForm.under));
      final path = pathOf(tester);
      final paragraph = tester.renderObject<RenderParagraph>(find.text(text, findRichText: true));
      final lines = paragraph.getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: text.length));
      expect(lines.length, greaterThan(1));
      for (final line in lines) {
        final middle = (line.left + line.right) / 2;
        expect(path.contains(Offset(middle, line.bottom - 1)), isTrue);
        expect(path.contains(Offset(middle, (line.top + line.bottom) / 2)), isFalse);
      }
    });

    testWidgets('is drawn once at the end of a story', (tester) async {
      await tester.pumpWidget(stroke(1, drawIn: true));
      final start = pathOf(tester).getBounds().width;
      await tester.pump(Motion.slow);
      final middle = pathOf(tester).getBounds().width;
      await tester.pump(Motion.slow);
      await tester.pump(const Duration(milliseconds: 1));
      expect(start, 0);
      expect(middle, inExclusiveRange(start, pathOf(tester).getBounds().width));
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('waits until the sheet with the text is there, and stays when that goes', (tester) async {
      await tester.pumpWidget(
        page(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showAppSheet<void>(
                context,
                builder: (_) =>
                    MarkerStroke(text: text, style: AppText.storyTitle, marker: MarkerColor.yellow, drawIn: true),
              ),
              child: const Text('aç'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('aç'));
      await tester.pump();
      while (ModalRoute.of(tester.element(painted))!.animation!.isAnimating) {
        expect(pathOf(tester).getBounds().width, 0);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
      final whole = pathOf(tester).getBounds().width;
      expect(whole, greaterThan(100));
      Navigator.pop(tester.element(painted));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(pathOf(tester).getBounds().width, whole);
      await tester.pumpAndSettle();
    });

    testWidgets('is simply there when the phone reduces motion', (tester) async {
      await tester.pumpWidget(stroke(1, drawIn: true, reduceMotion: true));
      await tester.pump();
      expect(pathOf(tester).getBounds().width, greaterThan(100));
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('SegmentedChoice', () {
    const pauses = [(0, 'Yok'), (1, '1 sn'), (2, '2 sn'), (3, 'Dokununca')];

    Future<List<int>> show(WidgetTester tester, {required double width}) async {
      final chosen = <int>[];
      await tester.pumpWidget(
        page(
          SizedBox(
            width: width,
            child: SegmentedChoice(options: pauses, value: 1, onChanged: chosen.add),
          ),
        ),
      );
      return chosen;
    }

    double top(WidgetTester tester, String text) => tester.getCenter(find.text(text)).dy;

    testWidgets('stands in one row where there is room', (tester) async {
      final chosen = await show(tester, width: 600);
      expect({for (final (_, text) in pauses) top(tester, text)}, hasLength(1));
      await tester.tap(find.text('2 sn'));
      expect(chosen, [2]);
    });

    testWidgets('takes a second row before it breaks a word', (tester) async {
      final chosen = await show(tester, width: 300);
      expect(top(tester, 'Yok'), top(tester, '1 sn'));
      expect(top(tester, '2 sn'), top(tester, 'Dokununca'));
      expect(top(tester, '2 sn'), greaterThan(top(tester, 'Yok')));
      await tester.tap(find.text('Dokununca'));
      expect(chosen, [3]);
    });

    testWidgets('is easy to hit and says which one is chosen', (tester) async {
      final semantics = tester.ensureSemantics();
      await show(tester, width: 600);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      expect(tester.getSemantics(find.text('1 sn')).flagsCollection.isSelected, Tristate.isTrue);
      expect(tester.getSemantics(find.text('Yok')).flagsCollection.isSelected, Tristate.isFalse);
      semantics.dispose();
    });
  });

  testWidgets('MarkerChoice names its colours, shows the chosen one and hands over another', (tester) async {
    final semantics = tester.ensureSemantics();
    final chosen = <MarkerColor>[];
    await tester.pumpWidget(
      page(MarkerChoice(value: MarkerColor.pink, nameOf: (marker) => marker.name, onChanged: chosen.add)),
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    expect(tester.getSemantics(find.bySemanticsLabel('pink')).flagsCollection.isSelected, Tristate.isTrue);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget, reason: 'not only the colour of the ring');
    await tester.tap(find.bySemanticsLabel('blue'));
    expect(chosen, [MarkerColor.blue]);
    semantics.dispose();
  });

  testWidgets('StepLine fills the steps so far and says the step', (tester) async {
    await tester.pumpWidget(page(const StepLine(step: 2, steps: 3, semanticLabel: '3 adımdan 2.')));
    expect([for (final part in tester.widgetList<ProgressLine>(find.byType(ProgressLine))) part.value], [1, 1, 0]);
    expect(find.bySemanticsLabel('3 adımdan 2.'), findsOneWidget);
  });

  testWidgets('Figure is one text, and only its number has the typeface of the stories', (tester) async {
    for (final (figure, size) in [
      (const Figure('4', unit: 'gün'), AppText.numeral.fontSize),
      (const Figure.small('4', unit: 'gün'), AppText.numeralSmall.fontSize),
    ]) {
      await tester.pumpWidget(page(figure));
      final text = tester.widget<RichText>(find.text('4 gün', findRichText: true)).text;
      final styles = <String, TextStyle?>{};
      text.visitChildren((span) {
        if (span case TextSpan(:final text?, :final style)) styles[text] = style;
        return true;
      });
      expect(styles['4']?.fontFamily, endsWith(AppFonts.english));
      expect(styles['4']?.fontSize, size);
      expect(styles[' gün']?.fontFamily, isNull, reason: 'like the text around it');
    }
  });

  group('SettingTile', () {
    Widget tile({VoidCallback? onPressed, double scale = 1}) => page(
      MediaQuery.withClampedTextScaling(
        minScaleFactor: scale,
        maxScaleFactor: scale,
        child: SizedBox(
          // The letters of the tests are as wide as they are high.
          width: 480,
          child: SettingTile(title: 'Günlük hedef', value: '10 dakika', onPressed: onPressed ?? () {}),
        ),
      ),
    );

    testWidgets('is one button over its whole width, which says how it is set', (tester) async {
      var pressed = 0;
      await tester.pumpWidget(tile(onPressed: () => pressed++));
      final data = tester.getSemantics(find.byType(SettingTile)).getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.label, 'Günlük hedef\n10 dakika');
      await tester.tapAt(tester.getRect(find.byType(SettingTile)).centerRight - const Offset(4, 0));
      expect(pressed, 1);
    });

    testWidgets('puts its value at the end, and below the title when the letters are large', (tester) async {
      await tester.pumpWidget(tile());
      Offset title() => tester.getTopLeft(find.text('Günlük hedef'));
      Offset value() => tester.getTopLeft(find.text('10 dakika'));
      expect(value().dy, title().dy);
      expect(value().dx, greaterThan(title().dx));
      await tester.pumpWidget(tile(scale: AppText.largestScale));
      expect(value().dy, greaterThan(title().dy));
      expect(value().dx, title().dx);
    });
  });

  testWidgets('AppTextField keeps a secret from the eye and from the keyboard, and says what is wrong', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    Widget field({bool secret = false, String? error}) =>
        page(AppTextField(label: 'Jeton', controller: controller, secret: secret, error: error));
    EditableText text() => tester.widget<EditableText>(find.byType(EditableText));
    await tester.pumpWidget(field());
    expect((text().obscureText, text().enableSuggestions, text().autocorrect), (false, true, true));
    await tester.pumpWidget(field(secret: true, error: 'Jeton geçersiz.'));
    expect((text().obscureText, text().enableSuggestions, text().autocorrect), (true, false, false));
    expect(text().enableIMEPersonalizedLearning, isFalse);
    expect(tester.widget<Text>(find.text('Jeton geçersiz.')).style!.color, AppColors.white.wrong);
    await tester.enterText(find.byType(AppTextField), 'abc');
    expect(controller.text, 'abc');
  });

  testWidgets('the typefaces bring their licences', (tester) async {
    registerFontLicenses();
    final entries = (await tester.runAsync(() => LicenseRegistry.licenses.toList()))!;
    for (final family in [AppFonts.english, AppFonts.ui]) {
      final entry = entries.singleWhere((entry) => entry.packages.contains(family));
      expect(entry.paragraphs.map((paragraph) => paragraph.text).join(' '), contains('SIL OPEN FONT LICENSE'));
    }
  });

  testWidgets('SelectBox says that it is chosen, and keeps its text in place', (tester) async {
    var pressed = 0;
    Widget box({required bool selected}) =>
        page(SelectBox(selected: selected, onPressed: () => pressed++, child: const Text('10 dakika')));
    await tester.pumpWidget(box(selected: false));
    final place = tester.getRect(find.text('10 dakika'));
    SemanticsFlags flags() => tester.getSemantics(find.byType(SelectBox)).getSemanticsData().flagsCollection;
    expect(flags().isSelected, Tristate.isFalse);
    expect(flags().isInMutuallyExclusiveGroup, isTrue);
    await tester.tap(find.byType(SelectBox));
    expect(pressed, 1);
    await tester.pumpWidget(box(selected: true));
    expect(flags().isSelected, Tristate.isTrue);
    expect(tester.getRect(find.text('10 dakika')), place);
  });

  group('StoryRow', () {
    testWidgets('is no button when it leads nowhere', (tester) async {
      await tester.pumpWidget(
        page(
          const StoryRow(
            order: 1,
            title: 'The Wrong Bus',
            titleSupport: 'Yanlış otobüs',
            info: '4 dakika, 86 kelime',
            status: StoryReady(),
          ),
        ),
      );
      expect(tester.getSemantics(find.byType(StoryRow)).getSemanticsData().flagsCollection.isButton, isFalse);
    });

    testWidgets('is one button for a screen reader, which says the status', (tester) async {
      var opened = 0;
      await tester.pumpWidget(
        page(
          row(
            const StoryStarted(label: '12 cümlenin 5’i okundu', position: '5 / 12'),
            onTap: () => opened++,
          ),
        ),
      );
      final semantics = tester.getSemantics(find.byType(StoryRow));
      expect(semantics.label, contains('The Wrong Bus'));
      expect(semantics.label, contains('Yanlış otobüs'));
      expect(semantics.label, contains('12 cümlenin 5’i okundu'));
      expect(semantics.label, isNot(contains('5 / 12')));
      expect(semantics.getSemanticsData().flagsCollection.isButton, isTrue);
      expect(semantics.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      await tester.tap(find.byType(StoryRow));
      expect(opened, 1);
    });

    testWidgets('marks a story that is read, wherever it is, and no other', (tester) async {
      const statuses = <StoryStatus>[
        StoryReady(),
        StoryNotDownloaded(label: 'İndirilmemiş'),
        StoryUnavailable(label: 'İnternet gerekir'),
        StoryDownloading(label: 'İndiriliyor', progress: 0.5),
        StoryStarted(label: 'Yarım', position: '5 / 12'),
      ];
      for (final status in statuses) {
        await tester.pumpWidget(page(row(status)));
        expect(find.byType(MarkerStroke), findsNothing, reason: '$status');
        await tester.pumpWidget(
          page(
            row(
              status,
              read: const ReadMark(label: 'Bitti', marker: MarkerColor.pink),
            ),
          ),
        );
        final stroke = tester.widget<MarkerStroke>(find.byType(MarkerStroke));
        // What is filled is what is read right now.
        expect((stroke.marker, stroke.form), (MarkerColor.pink, MarkerForm.under));
        final said = tester.getSemantics(find.byType(StoryRow)).label;
        expect(said, allOf(contains('Bitti'), contains(status.label ?? '')));
      }
    });

    testWidgets('tells a screen reader what a long press leads to', (tester) async {
      var pressed = 0;
      await tester.pumpWidget(page(row(const StoryReady(), onLongPress: () => pressed++)));
      final semantics = tester.getSemantics(find.byType(StoryRow));
      expect(semantics.getSemanticsData().hasAction(SemanticsAction.longPress), isTrue);
      expect(semantics.hintOverrides?.onLongPressHint, 'Seçenekler');
      await tester.longPress(find.byType(StoryRow));
      expect(pressed, 1);
    });
  });

  group('ChoiceOption', () {
    testWidgets('can be chosen while the question is open', (tester) async {
      var chosen = 0;
      await tester.pumpWidget(page(ChoiceOption(text: 'bilet', onPressed: () => chosen++)));
      await tester.tap(find.text('bilet'));
      expect(chosen, 1);
      expect(tester.getSize(find.byType(ChoiceOption)).height, greaterThanOrEqualTo(Sizes.control));
    });

    testWidgets('says and shows whether it was right, not only by its colour', (tester) async {
      Widget option(ChoiceState state, String? label) =>
          page(ChoiceOption(text: 'bilet', state: state, stateLabel: label, onPressed: null));
      final icons = <IconData?>{};
      for (final (state, label) in [(ChoiceState.correct, 'Doğru'), (ChoiceState.wrong, 'Yanlış')]) {
        await tester.pumpWidget(option(state, label));
        icons.add(tester.widget<Icon>(find.byType(Icon)).icon);
        expect(tester.getSemantics(find.byType(ChoiceOption)).label, allOf(contains(label), contains('bilet')));
      }
      await tester.pumpWidget(option(ChoiceState.other, null));
      icons.add(tester.widget<Icon>(find.byType(Icon)).icon);
      expect(icons, hasLength(3));
      expect(() => ChoiceOption(text: 'bilet', state: ChoiceState.wrong, onPressed: null), throwsAssertionError);
    });

    testWidgets('does not move when it is answered', (tester) async {
      await tester.pumpWidget(page(ChoiceOption(text: 'bilet', onPressed: () {})));
      final before = tester.getRect(find.text('bilet'));
      await tester.pumpWidget(
        page(const ChoiceOption(text: 'bilet', state: ChoiceState.correct, stateLabel: 'Doğru', onPressed: null)),
      );
      expect(tester.getRect(find.text('bilet')), before);
    });
  });

  testWidgets('a toast goes away by itself and a new one replaces it', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      page(
        Builder(
          builder: (inner) {
            context = inner;
            return const SizedBox();
          },
        ),
      ),
    );
    showAppToast(context, 'Birinci');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    showAppToast(context, 'İkinci');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Birinci'), findsNothing);
    expect(find.text('İkinci'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('İkinci'), findsNothing);
  });

  testWidgets('a message stands in the upper third of the screen', (tester) async {
    await tester.pumpWidget(
      page(StateMessage(title: 'Başlık', body: 'Açıklama', actionLabel: 'Yeniden dene', onAction: () {})),
    );
    final screen = tester.getSize(find.byType(Scaffold));
    expect(tester.getTopLeft(find.text('Başlık')).dy, lessThan(screen.height / 3));
    expect(tester.getTopLeft(find.text('Başlık')).dx, tester.element(find.byType(StateMessage)).gutter);
  });

  group('AppSheet', () {
    Future<void> open(WidgetTester tester, Widget content, {double keyboard = 0}) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 800);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        page(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showAppSheet<void>(context, builder: (_) => content),
              child: const Text('aç'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('aç'));
      await tester.pumpAndSettle();
      if (keyboard > 0) {
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await tester.pumpAndSettle();
      }
    }

    testWidgets('lies over a page inside a page', (tester) async {
      await tester.pumpWidget(
        page(
          Navigator(
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (context) => TextButton(
                onPressed: () => showAppSheet<void>(context, builder: (_) => const Text('sayfa')),
                child: const Text('aç'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('aç'));
      await tester.pumpAndSettle();
      expect(find.ancestor(of: find.text('sayfa'), matching: find.byType(Navigator)), findsOneWidget);
    });

    testWidgets('offers what can be done as whole lines', (tester) async {
      var done = 0;
      await open(tester, SheetAction(icon: Icons.replay_rounded, label: 'Baştan başla', onPressed: () => done++));
      expect(tester.getSize(find.byType(SheetAction)).height, Sizes.control);
      expect(tester.getSemantics(find.byType(SheetAction)).getSemanticsData().flagsCollection.isButton, isTrue);
      await tester.tapAt(tester.getRect(find.byType(SheetAction)).centerRight - const Offset(8, 0));
      expect(done, 1);
    });

    testWidgets('keeps its content above the keyboard', (tester) async {
      await open(tester, const Text('en alttaki satır'), keyboard: 300);
      expect(tester.getBottomLeft(find.text('en alttaki satır')).dy, lessThanOrEqualTo(500));
    });

    testWidgets('has its full height and a fixed end when there is a footer', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 800);
      addTearDown(tester.view.reset);
      for (final lines in [1, 60]) {
        await tester.pumpWidget(
          page(
            Builder(
              builder: (context) => TextButton(
                onPressed: () => showAppSheet<void>(
                  context,
                  builder: (_) => Column(children: [for (var i = 0; i < lines; i++) Text('satır $i')]),
                  footer: (_) => const Text('son'),
                ),
                child: const Text('aç'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('aç'));
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(find.text('satır 0')).dy, closeTo(Sizes.tapTarget + 28, 1), reason: '$lines');
        expect(tester.getBottomLeft(find.text('son')).dy, 800 - Space.x4, reason: '$lines');
        await tester.tapAt(const Offset(200, Sizes.tapTarget / 2));
        await tester.pumpAndSettle();
        expect(find.text('son'), findsNothing);
      }
    });

    testWidgets('leaves room above it to touch, however long it is', (tester) async {
      await open(tester, Column(children: [for (var i = 0; i < 60; i++) Text('satır $i')]));
      await tester.tapAt(const Offset(200, Sizes.tapTarget / 2));
      await tester.pumpAndSettle();
      expect(find.text('satır 0'), findsNothing);
    });

    testWidgets('is pulled down by its grip, also when its content is long', (tester) async {
      await open(tester, Column(children: [for (var i = 0; i < 60; i++) Text('satır $i')]));
      expect(find.text('satır 0'), findsOneWidget);
      final top = tester.getTopLeft(find.text('satır 0')).dy;
      await tester.flingFrom(Offset(200, top - 18), const Offset(0, 400), 2000);
      await tester.pumpAndSettle();
      expect(find.text('satır 0'), findsNothing);
    });
  });

  group('askBeforeLosing', () {
    Future<List<bool>> ask(WidgetTester tester) async {
      final answers = <bool>[];
      await tester.pumpWidget(
        page(
          Builder(
            builder: (context) => TextButton(
              onPressed: () async => answers.add(
                await askBeforeLosing(context, title: 'Çıkılsın mı?', body: 'Kaydedilmez.', agree: 'Çık', keep: 'Dön'),
              ),
              child: const Text('aç'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('aç'));
      await tester.pumpAndSettle();
      expect(answers, isEmpty);
      return answers;
    }

    for (final (name, leave, agreed) in [
      ('agreeing', (WidgetTester tester) => tester.tap(find.text('Çık')), true),
      ('keeping it', (WidgetTester tester) => tester.tap(find.text('Dön')), false),
      ('pulling the sheet away', (WidgetTester tester) => tester.tapAt(const Offset(200, 20)), false),
    ]) {
      testWidgets('$name means $agreed', (tester) async {
        final answers = await ask(tester);
        await leave(tester);
        await tester.pumpAndSettle();
        expect(answers, [agreed]);
        expect(find.text('Çıkılsın mı?'), findsNothing);
      });
    }
  });

  testWidgets('Disclosure opens and closes, and says which', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(page(const Disclosure(title: 'Neden?', child: Text('Çünkü'))));
    Tristate expanded() => tester.getSemantics(find.text('Neden?')).flagsCollection.isExpanded;
    expect(find.text('Çünkü'), findsNothing);
    expect(expanded(), Tristate.isFalse);
    await tester.tap(find.text('Neden?'));
    await tester.pumpAndSettle();
    expect(find.text('Çünkü'), findsOneWidget);
    expect(expanded(), Tristate.isTrue);
    await tester.tap(find.text('Neden?'));
    await tester.pumpAndSettle();
    expect(find.text('Çünkü'), findsNothing);
    semantics.dispose();
  });

  testWidgets('TaskBar leaves, and says where the reader is only once', (tester) async {
    final semantics = tester.ensureSemantics();
    var left = 0;
    await tester.pumpWidget(
      page(
        TaskBar(
          leaveLabel: 'Kapat',
          onLeave: () => left++,
          progress: 0.2,
          marker: MarkerColor.yellow,
          progressLabel: '5 sorudan 2.',
          position: '2 / 5',
        ),
      ),
    );
    await tester.tap(find.byTooltip('Kapat'));
    expect(left, 1);
    expect(find.text('2 / 5'), findsOneWidget);
    expect(find.bySemanticsLabel('5 sorudan 2.'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('2 / 5')), findsNothing);
    semantics.dispose();
  });

  testWidgets('TaskPage scrolls between its bar and its footer', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(AppColors.white),
        home: TaskPage(
          bar: const Text('üst'),
          footer: AppButton(label: 'alt', onPressed: () {}),
          children: [for (var i = 0; i < 60; i++) Text('satır $i')],
        ),
      ),
    );
    final bar = tester.getTopLeft(find.text('üst'));
    final footer = tester.getTopLeft(find.text('alt'));
    await tester.drag(find.text('satır 3'), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect((tester.getTopLeft(find.text('üst')), tester.getTopLeft(find.text('alt'))), (bar, footer));
    expect(tester.getBottomLeft(find.text('satır 59')).dy, lessThan(footer.dy));
  });

  group('the only thing that turns', () {
    testWidgets('looks the same wherever it stands', (tester) async {
      for (final paper in PaperTheme.values) {
        final colors = AppColors.forPaper(paper);
        await tester.pumpWidget(page(const Spinner(semanticLabel: 'Açılıyor'), paper: paper));
        await tester.pump(const Duration(seconds: 1));
        expect(tester.getSize(find.byType(CircularProgressIndicator)), const Size.square(Sizes.spinner));
        final ring = tester.widget<CircularProgressIndicator>(find.byType(CircularProgressIndicator));
        expect((ring.strokeWidth, ring.color, ring.backgroundColor), (Strokes.thick, colors.action, null));
        expect(find.bySemanticsLabel('Açılıyor'), findsOneWidget);
      }
    });

    testWidgets('has a bed once it is known how much there is', (tester) async {
      await tester.pumpWidget(page(const Spinner(value: 0.4, semanticLabel: null)));
      final ring = tester.widget<CircularProgressIndicator>(find.byType(CircularProgressIndicator));
      expect((ring.value, ring.backgroundColor), (0.4, AppColors.white.track));
    });
  });

  test('the slider and the name of a button are made of the same things as the rest', () {
    for (final paper in PaperTheme.values) {
      final colors = AppColors.forPaper(paper);
      final theme = buildAppTheme(colors);
      expect(theme.sliderTheme.trackHeight, Sizes.progressLine);
      expect(theme.sliderTheme.inactiveTrackColor, colors.track);
      expect((theme.tooltipTheme.decoration! as BoxDecoration).color, colors.ink);
      expect(theme.tooltipTheme.textStyle!.color, colors.paper);
    }
  });
}
