import 'dart:ui' show Tristate;

import 'package:design_system/design_system.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/fake_content.dart';
import 'support/screens.dart';

Future<ProviderContainer> open(WidgetTester tester) {
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  addTearDown(tester.view.reset);
  return openApp(tester, FakeContent()..publish(catalog()));
}

Finder title(String text) => find.descendant(of: find.byType(TitledPage), matching: find.text(text));
Finder tab(String text) => find.descendant(of: tabs, matching: find.text(text));

void main() {
  testWidgets('opens the library; the tabs lead to the other screens', (tester) async {
    await open(tester);
    expect(title('Kütüphane'), findsOneWidget);
    for (final name in ['Tekrar', 'İlerleme', 'Kütüphane']) {
      await tester.tap(tab(name));
      await tester.pumpAndSettle();
      expect(title(name), findsOneWidget);
      expect(find.byType(TitledPage), findsOneWidget);
    }
  });

  testWidgets('the open tab is said and shown without a colour', (tester) async {
    await open(tester);
    await tester.tap(tab('Tekrar'));
    await tester.pumpAndSettle();
    TextStyle styleOf(String name) => tester.renderObject<RenderParagraph>(tab(name)).text.style!;
    expect(styleOf('Tekrar').color, AppColors.white.ink);
    expect(styleOf('Tekrar').fontWeight, FontWeight.w600);
    expect(styleOf('Kütüphane').color, AppColors.white.pencil);
    bool selected(String name) =>
        tester.getSemantics(tab(name)).getSemanticsData().flagsCollection.isSelected == Tristate.isTrue;
    expect(selected('Tekrar'), isTrue);
    expect(selected('Kütüphane'), isFalse);
  });

  testWidgets('follows the light and dark setting of the phone', (tester) async {
    await open(tester);
    Color paper() => Theme.of(tester.element(tabs)).scaffoldBackgroundColor;
    expect(paper(), AppColors.white.paper);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(paper(), AppColors.night.paper);
  });

  testWidgets('the bars of the phone take the paper: its colour, and signs that can be seen on it', (tester) async {
    final container = await open(tester);
    for (final paper in PaperTheme.values) {
      await container.read(preferencesStoreProvider).choose(Choice.theme, paper);
      await tester.pumpAndSettle();
      final colors = AppColors.forPaper(paper);
      final signs = colors.brightness == Brightness.dark ? Brightness.light : Brightness.dark;
      final bars = SystemChrome.latestStyle!;
      expect(bars.statusBarColor, colors.paper, reason: '$paper: the bar at the top');
      expect(bars.statusBarIconBrightness, signs, reason: '$paper: the signs at the top');
      expect(bars.statusBarBrightness, colors.brightness, reason: '$paper: what the iPhone is told');
      expect(bars.systemNavigationBarColor, colors.paper, reason: '$paper: the bar at the bottom');
      expect(bars.systemNavigationBarIconBrightness, signs, reason: '$paper: the signs at the bottom');
    }
  });

  group('the first picture of the next start, which the phone draws before the app runs,', () {
    /// What MainActivity was told, one after the other.
    List<Object?> listen(WidgetTester tester) {
      const channel = MethodChannel('litline/launch_paper');
      final told = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
        told.add('${call.method} ${call.arguments}');
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
      return told;
    }

    testWidgets('is as bright as the paper that was chosen: Android is told and keeps it', (tester) async {
      final told = listen(tester);
      final container = await open(tester);
      expect(told, ['setNightMode auto'], reason: 'nothing was chosen: like the phone');
      Future<void> choose(PaperTheme paper) async {
        await container.read(preferencesStoreProvider).choose(Choice.theme, paper);
        await tester.pumpAndSettle();
      }

      await choose(PaperTheme.night);
      expect(told.last, 'setNightMode yes');
      await choose(PaperTheme.straw);
      expect(told.last, 'setNightMode no');
      await choose(PaperTheme.white);
      expect(told, hasLength(3), reason: 'as light as before: nothing new to tell');
      await container.read(preferencesStoreProvider).choose(Choice.theme, null);
      await tester.pumpAndSettle();
      expect(told.last, 'setNightMode auto');
    });

    testWidgets('follows the setting of the iPhone: that one cannot be told', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final told = listen(tester);
      final container = await open(tester);
      await container.read(preferencesStoreProvider).choose(Choice.theme, PaperTheme.night);
      await tester.pumpAndSettle();
      debugDefaultTargetPlatformOverride = null;
      expect(told, isEmpty);
    });
  });

  testWidgets('follows the text size of the phone up to a limit and fits on a small one', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    await open(tester);
    expect(tester.renderObject<RenderParagraph>(title('Kütüphane')).textScaler.scale(10), 10 * AppText.largestScale);
    for (final name in ['Tekrar', 'İlerleme', 'Kütüphane']) {
      expect(tester.renderObject<RenderParagraph>(tab(name)).didExceedMaxLines, isFalse);
    }
  });

  testWidgets('a wide screen has the tabs at its side and the page as a column in the middle of the rest', (
    tester,
  ) async {
    // Beside the tabs there is room for one column, not for two.
    const window = Size(900, 1200);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = window;
    await open(tester);
    expect(find.byType(NavigationBar), findsNothing);
    final rail = tester.getRect(find.byType(NavigationRail));
    expect((rail.left, rail.width, rail.bottom), (0, Sizes.rail, window.height));
    // The tabs start as far below the top as the page beside them does.
    expect(rail.top, Space.x6);
    // The column is in the middle of the window, as on a page that has no tabs beside it.
    expect(tester.getTopLeft(title('Kütüphane')).dx, (window.width - PageLayout.column) / 2 + Space.x8);
    for (final name in ['Tekrar', 'İlerleme', 'Kütüphane']) {
      await tester.tap(tab(name));
      await tester.pumpAndSettle();
      expect(title(name), findsOneWidget);
    }
  });

  testWidgets('with room for two columns beside the tabs, the pages of all tabs begin at the same place', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1180, 820);
    await open(tester);
    final places = <Offset>{};
    for (final name in ['Kütüphane', 'Tekrar', 'İlerleme']) {
      await tester.tap(tab(name));
      await tester.pumpAndSettle();
      places.add(tester.getTopLeft(title(name)));
    }
    // Right beside the tabs, so that the two columns have the whole room.
    expect(places, {Offset(Sizes.rail + Space.x8, places.single.dy)});
    // The pages that are read line by line stay a column in the middle.
    await tester.tap(find.byTooltip('Ayarlar'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(title('Ayarlar')).dx, (1180 - PageLayout.column) / 2 + Space.x8);
  });

  testWidgets('a page keeps where it is when the window gets wide and narrow again', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    await open(tester);
    await tester.tap(tab('İlerleme'));
    await tester.pumpAndSettle();
    final page = tester.state(find.byType(Scrollable).last);
    for (final window in [const Size(844, 600), const Size(1180, 820), const Size(390, 844)]) {
      tester.view.physicalSize = window;
      await tester.pumpAndSettle();
      expect(title('İlerleme'), findsOneWidget);
      expect(tester.state(find.byType(Scrollable).last), same(page));
    }
  });
}
