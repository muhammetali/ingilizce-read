import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/progress/review_scheduler.dart';
import 'package:litline/features/library/presentation/library_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/fake_content.dart';
import 'support/screens.dart';

/// The review and the progress, as far as they are.
void main() {
  Future<ProviderContainer> openTab(WidgetTester tester, String name, {List<ProgressEvent> before = const []}) async {
    final container = await openApp(tester, FakeContent()..publish(catalog()));
    await container.read(eventLogProvider).appendAll(before);
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(name)));
    await tester.pumpAndSettle();
    return container;
  }

  WordTapped look(String word) => WordTapped(
    'story',
    sentence: 0,
    token: 0,
    word: MetWord(
      lexeme: '$word|NOUN',
      sentence: 0,
      token: 0,
      sentenceText: word,
      tokenStart: 0,
      tokenEnd: word.length,
      contextGloss: 'anlam',
      lexemeGloss: 'anlam',
    ),
  );

  group('the review', () {
    testWidgets('without a word says how one comes there, and leads to the library', (tester) async {
      await openTab(tester, 'Tekrar');
      expect(find.text('Henüz kelimen yok'), findsOneWidget);
      await tester.tap(find.text('Kütüphaneye git'));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryScreen), findsOneWidget);
    });

    testWidgets('counts the words in their groups', (tester) async {
      final semantics = tester.ensureSemantics();
      await openTab(tester, 'Tekrar', before: [look('bus'), look('ticket'), look('bus')]);
      expect(find.text('Henüz kelimen yok'), findsNothing);
      expect(find.text('Kelimelerin'), findsOneWidget);
      expect(find.bySemanticsLabel('Yeni\n2'), findsOneWidget);
      for (final other in ['Öğreniliyor', 'Sağlam', 'Öğrenildi']) {
        expect(find.bySemanticsLabel('$other\n0'), findsOneWidget);
      }
      semantics.dispose();
    });

    test('has a group for each box', () {
      expect(
        [for (var box = 1; box <= BoxScheduler.learned; box++) WordGroup.ofBox(box)],
        [
          WordGroup.fresh,
          WordGroup.learning,
          WordGroup.learning,
          WordGroup.learning,
          WordGroup.firm,
          WordGroup.learned,
        ],
      );
    });
  });

  testWidgets('the progress shows the goal of the day, which can be changed there', (tester) async {
    await openTab(tester, 'İlerleme', before: const [ActiveTime(seconds: 200, screen: ActiveScreen.reader)]);
    expect(find.text('Bugün 3 / 10 dakika'), findsOneWidget);
    await tester.tap(find.text('Bugün 3 / 10 dakika'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(SelectBox, '5 dakika'));
    await tester.pumpAndSettle();
    expect(find.text('Bugün 3 / 5 dakika'), findsOneWidget);
  });

  group('good screens:', () {
    testOnPhones('the review without and with words', (tester) async {
      final container = await openTab(tester, 'Tekrar');
      await expectGoodScreen(tester, container, 'review_empty');
      await container.read(eventLogProvider).append(look('bus'));
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'review_words');
    });

    testOnPhones('the progress', (tester) async {
      final container = await openTab(tester, 'İlerleme');
      await expectGoodScreen(tester, container, 'progress');
    });
  });
}
