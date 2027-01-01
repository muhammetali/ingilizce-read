import 'dart:async';

import 'package:clock/clock.dart';
import 'package:design_system/design_system.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/app/paths.dart';
import 'package:litline/app/router.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/features/library/presentation/library_screen.dart';
import 'package:litline/features/progress/presentation/progress_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/device.dart';
import 'support/fake_content.dart';
import 'support/screens.dart';

/// The progress, and the news that the goal of the day is reached.
void main() {
  Finder tab(String name) => find.descendant(of: tabs, matching: find.text(name));

  /// With a story read to its end, and minutes read on days before today, given by how many days ago.
  Future<ProviderContainer> openProgress(
    WidgetTester tester, {
    Map<int, int> minutes = const {},
    List<ProgressEvent> before = const [],
    Future<void> Function(ProviderContainer container)? prepare,
  }) async {
    final content = FakeContent();
    content.publish(content.stories(3));
    final container = await openApp(tester, content);
    final now = clock.now();
    final log = container.read(eventLogProvider);
    // The goal of the reader stood before.
    await withClock(
      Clock.fixed(DateTime(now.year, now.month, now.day - 30)),
      () => log.append(const DailyGoalChanged(minutes: 10)),
    );
    for (final MapEntry(key: daysAgo, value: read) in minutes.entries) {
      await withClock(
        Clock.fixed(DateTime(now.year, now.month, now.day - daysAgo, now.hour, now.minute)),
        () => log.append(ActiveTime(seconds: read * 60, screen: ActiveScreen.reader)),
      );
    }
    await log.appendAll(before);
    await prepare?.call(container);
    await tester.tap(tab('İlerleme'));
    await tester.pumpAndSettle();
    return container;
  }

  List<double> week(WidgetTester tester) => [
    for (final line in tester.widgetList<ProgressLine>(
      find.descendant(of: find.bySemanticsLabel(RegExp('^Son yedi gün')), matching: find.byType(ProgressLine)),
    ))
      line.value,
  ];

  testWidgets('the goal of the day can be changed there', (tester) async {
    await openProgress(tester, minutes: {0: 3});
    expect(find.text('Bugün'), findsOneWidget);
    await tester.tap(find.text('3 / 10 dakika', findRichText: true));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(SelectBox, '5 dakika'));
    await tester.pumpAndSettle();
    expect(find.text('3 / 5 dakika', findRichText: true), findsOneWidget);
  });

  testWidgets('the streak ends with yesterday while today is open, and the week shows each day', (tester) async {
    await openProgress(tester, minutes: {5: 10, 3: 10, 2: 11, 1: 25, 0: 4});
    expect(find.text('Seri'), findsOneWidget);
    expect(find.text('3 gün', findRichText: true), findsOneWidget);
    expect(find.bySemanticsLabel('Son yedi günün 4 gününde hedef tamam'), findsOneWidget);
    // Each line is filled as far as the goal of its day was reached.
    expect(week(tester), [0, 1, 0, 1, 1, 1, closeTo(0.4, 0.001)]);
  });

  testWidgets('the lines of the week stand side by side on the smallest phone with the largest text', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = AppText.largestScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await openProgress(tester, minutes: {1: 10});
    final lines = find.descendant(
      of: find.bySemanticsLabel(RegExp('^Son yedi gün')),
      matching: find.byType(ProgressLine),
      skipOffstage: false,
    );
    expect({for (var day = 0; day < 7; day++) tester.getTopLeft(lines.at(day)).dy}, hasLength(1));
  });

  testWidgets('the week is named by its days, today last', (tester) async {
    await openProgress(tester);
    final names = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
    final today = clock.now().subtract(const Duration(hours: 4)).weekday;
    final shown = [
      for (final text in tester.widgetList<Text>(
        find.descendant(of: find.bySemanticsLabel(RegExp('^Son yedi gün')), matching: find.byType(Text)),
      ))
        text.data,
    ];
    expect(shown, [for (var day = 0; day < 7; day++) names[(today + day) % 7]]);
  });

  MetWord word(String lemma) => MetWord(
    lexeme: '$lemma|NOUN',
    sentence: 0,
    token: 0,
    sentenceText: lemma,
    tokenStart: 0,
    tokenEnd: lemma.length,
    contextGloss: 'tr $lemma',
    lexemeGloss: 'tr $lemma',
  );

  group('its parts', () {
    Future<Map<String, Rect>> places(WidgetTester tester) async {
      final container = await openProgress(tester);
      await container.read(eventLogProvider).append(WordTapped('story-1', sentence: 0, token: 0, word: word('bus')));
      await tester.pumpAndSettle();
      return {
        'today': tester.getRect(find.text('Bugün')),
        'streak': tester.getRect(find.text('Seri')),
        'week': tester.getRect(find.bySemanticsLabel(RegExp('^Son yedi gün'))),
        'level': tester.getRect(find.widgetWithText(LevelChip, 'A1')),
        'words': tester.getRect(find.text('1 kelimeye baktın.')),
      };
    }

    testWidgets('stand two by two in a window with room for two columns', (tester) async {
      useTabletOnItsSide(tester);
      final semantics = tester.ensureSemantics();
      final {'today': today, 'streak': streak, 'week': week, 'level': level, 'words': words} = await places(tester);
      // Today beside the streak, and below them the level beside the words.
      expect(streak.top, today.top);
      expect(streak.left, greaterThan(today.left + 400));
      expect(level.left, today.left);
      expect(level.top, greaterThan(week.bottom));
      expect(words.left, streak.left);
      expect(words.top, greaterThan(week.bottom));
      expect(words.top, lessThan(level.bottom + 40));
      semantics.dispose();
    });

    testWidgets('lie one below the other on a phone', (tester) async {
      final semantics = tester.ensureSemantics();
      final parts = await places(tester);
      expect({for (final part in parts.values) part.left}, hasLength(1));
      final tops = [for (final part in parts.values) part.top];
      expect(tops, [...tops]..sort());
      semantics.dispose();
    });
  });

  testWidgets('the level shows how many of its stories are read', (tester) async {
    final container = await openProgress(tester);
    expect(find.widgetWithText(LevelChip, 'A1'), findsOneWidget);
    expect(find.text('0 / 3 hikâye'), findsOneWidget);
    final log = container.read(eventLogProvider);
    // One is finished, twice; another is only begun.
    await log.appendAll(const [
      StoryCompleted('story-1', mode: ReadingMode.listen, seconds: 60),
      StoryCompleted('story-1', mode: ReadingMode.reread, seconds: 60),
      SentenceFinished('story-2', sentence: 0, mode: ReadingMode.listen),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('1 / 3 hikâye'), findsOneWidget);
  });

  testWidgets('words that were looked up are counted, and the learned ones among them', (tester) async {
    final container = await openProgress(tester);
    expect(find.textContaining('baktın'), findsNothing);
    await container.read(eventLogProvider).appendAll([
      for (final lemma in ['bus', 'way', 'bus', 'ticket'])
        WordTapped('story-1', sentence: 0, token: 0, word: word(lemma)),
      // Only answered wrong, never looked up.
      QuizAnswered('story-1', kind: QuizItemKind.word, index: 0, correct: false, word: word('driver')),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('3 kelimeye baktın.'), findsOneWidget);
    final database = container.read(databaseProvider);
    await (database.update(database.lexemeState)..where((row) => row.lexeme.isIn(['bus|NOUN', 'driver|NOUN']))).write(
      const LexemeStateCompanion(box: Value(6), dueDay: Value(null)),
    );
    await tester.pumpAndSettle();
    expect(find.text('3 kelimeye baktın, 1 tanesini öğrendin.'), findsOneWidget);
  });

  testWidgets('it says so when the progress cannot be read, and the settings stay in reach', (tester) async {
    await openProgress(
      tester,
      prepare: (container) => container.read(databaseProvider).customStatement('DROP TABLE lexeme_state'),
    );
    expect(find.text('İlerlemen açılamadı'), findsOneWidget);
    expect(find.byTooltip('Ayarlar'), findsOneWidget);
  });

  testWidgets('it can be read again after that', (tester) async {
    final container = await openProgress(
      tester,
      prepare: (container) =>
          container.read(databaseProvider).customStatement('ALTER TABLE lexeme_state RENAME TO out_of_reach'),
    );
    final again = find.widgetWithText(AppButton, 'Yeniden dene');
    await tester.tap(again);
    await tester.pumpAndSettle();
    expect(find.text('İlerlemen açılamadı'), findsOneWidget);
    await container.read(databaseProvider).customStatement('ALTER TABLE out_of_reach RENAME TO lexeme_state');
    await tester.tap(again);
    await tester.pumpAndSettle();
    expect(find.text('İlerlemen açılamadı'), findsNothing);
    expect(find.text('Seri'), findsOneWidget);
  });

  group('the news that the goal of the day is reached', () {
    const news = 'Bugünkü hedef tamam';
    final toast = find.descendant(of: find.byType(SnackBar), matching: find.text(news));

    /// The page has come and what the page before it wrote down is known, but a toast is still there.
    Future<void> arrive(WidgetTester tester) async {
      await pumpAFewTimes(tester);
      await pumpAFewTimes(tester);
    }

    /// It counts its three seconds from the moment it has come to rest.
    Future<void> untilToastIsGone(WidgetTester tester) async {
      for (var second = 0; second < 5; second++) {
        await tester.pump(const Duration(seconds: 1));
      }
    }

    late FakeDevice device;
    setUp(() => device = FakeDevice());

    Future<ProviderContainer> readAlmostEnough(WidgetTester tester) async {
      final content = FakeContent();
      content.publish(content.stories(2));
      final container = await openApp(tester, content, device: device);
      await container
          .read(eventLogProvider)
          .append(const ActiveTime(seconds: 595, screen: ActiveScreen.reader, storyId: 'story-1'));
      final brought = container.read(storyOpenerProvider).bring('story-1');
      await tester.pumpAndSettle();
      await brought;
      unawaited(container.read(routerProvider).push(Paths.toReader('story-1')));
      await tester.pumpAndSettle();
      // Whoever touches the page is reading.
      await tester.tapAt(tester.getCenter(find.byType(SingleChildScrollView)));
      await tester.pump(const Duration(seconds: 10));
      return container;
    }

    testWidgets('comes when the reader is back from a story, and only once', (tester) async {
      await readAlmostEnough(tester);
      expect(find.text(news), findsNothing);
      await tester.tap(find.byTooltip('Kapat'));
      await arrive(tester);
      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(toast, findsOneWidget);
      await untilToastIsGone(tester);
      expect(toast, findsNothing);
      await tester.tap(tab('İlerleme'));
      await tester.pumpAndSettle();
      expect(find.byType(ProgressScreen), findsOneWidget);
      expect(toast, findsNothing);
    });

    testWidgets('waits as long as a story is being read', (tester) async {
      final container = await readAlmostEnough(tester);
      await container.read(eventLogProvider).append(const ActiveTime(seconds: 60, screen: ActiveScreen.reader));
      await arrive(tester);
      expect(find.text(news), findsNothing);
      await tester.tap(find.byTooltip('Kapat'));
      await arrive(tester);
      expect(toast, findsOneWidget);
      await untilToastIsGone(tester);
    });

    testWidgets('stands at the end of the story that completed it, and does not come again', (tester) async {
      await readAlmostEnough(tester);
      await hearAll(tester, device);
      await tester.pumpAndSettle();
      expect(find.text('Bitti.'), findsOneWidget);
      expect(find.text(news), findsOneWidget);
      await tester.tap(find.text('Kütüphaneye dön'));
      await arrive(tester);
      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(toast, findsNothing);
    });
  });

  group('good screens:', () {
    testOnPhones('the progress', (tester) async {
      final container = await openProgress(
        tester,
        minutes: {5: 10, 3: 10, 2: 11, 1: 25, 0: 6},
        before: const [StoryCompleted('story-1', mode: ReadingMode.listen, seconds: 60)],
      );
      await expectGoodScreen(tester, container, 'progress');
    }, isWide: true);
  });
}
