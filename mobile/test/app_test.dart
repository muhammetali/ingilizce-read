import 'dart:ui' show Tristate;

import 'package:design_system/design_system.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/app/app.dart';
import 'package:material_ui/material_ui.dart';

Future<void> open(WidgetTester tester) async {
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const ProviderScope(child: LitlineApp()));
  await tester.pumpAndSettle();
}

Finder title(String text) => find.descendant(of: find.byType(TitledPage), matching: find.text(text));
Finder tab(String text) => find.descendant(of: find.byType(NavigationBar), matching: find.text(text));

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
    Color paper() => Theme.of(tester.element(find.byType(NavigationBar))).scaffoldBackgroundColor;
    expect(paper(), AppColors.white.paper);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(paper(), AppColors.night.paper);
  });

  testWidgets('follows the text size of the phone up to 1.6 and fits on a small one', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    await open(tester);
    expect(tester.renderObject<RenderParagraph>(title('Kütüphane')).textScaler.scale(10), 16);
    for (final name in ['Tekrar', 'İlerleme', 'Kütüphane']) {
      expect(tester.renderObject<RenderParagraph>(tab(name)).didExceedMaxLines, isFalse);
    }
  });

  testWidgets('a wide screen shows the page as a column in the middle', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 1200);
    await open(tester);
    expect(tester.getTopLeft(title('Kütüphane')).dx, (1000 - Space.readingColumn) / 2 + Space.screen);
  });
}
