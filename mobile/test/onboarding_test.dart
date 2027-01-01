import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/content/stored_stories.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/progress/reader_profile.dart';
import 'package:litline/core/database/database.dart' show databaseProvider;
import 'package:litline/core/database/tables.dart' show EventType;
import 'package:litline/features/library/presentation/library_screen.dart';
import 'package:litline/features/onboarding/presentation/goal_screen.dart';
import 'package:litline/features/onboarding/presentation/level_screen.dart';
import 'package:litline/features/onboarding/presentation/live_sentence.dart';
import 'package:litline/features/onboarding/presentation/welcome_screen.dart';
import 'package:litline/features/reader/presentation/reader_screen.dart';
import 'package:material_ui/material_ui.dart' show SnackBar;
import 'package:reader/reader.dart';

import 'support/app.dart';
import 'support/fake_content.dart';
import 'support/phone.dart';
import 'support/screens.dart';

void main() {
  late FakeContent content;
  setUp(() => content = FakeContent());

  /// The first start of a new phone without a network. The pen of the first screen never rests, so nothing can settle.
  Future<ProviderContainer> open(WidgetTester tester, {bool still = true}) async {
    if (still) {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      addTearDown(tester.platformDispatcher.clearAllTestValues);
    }
    final seed = seedFrom(content, content.stories(1));
    content.broken = DioExceptionType.connectionError;
    if (!still) content.hold = Future.value();
    return openApp(tester, content, seed: seed, newcomer: true);
  }

  /// The story that is open, if one is.
  String? storyOpen(WidgetTester tester) => find.byType(ReaderScreen).evaluate().isEmpty
      ? null
      : tester.widget<ReaderScreen>(find.byType(ReaderScreen)).storyId;

  /// The first two steps, up to the question for the goal.
  Future<void> answerUpToGoal(WidgetTester tester) async {
    await tester.tap(find.text('Başla'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Başlangıç'));
    await tester.pump();
    await tester.tap(find.text('Devam et'));
    await tester.pumpAndSettle();
  }

  testWidgets('three taps lead from a new phone to the first story, and the stories lie below it', (tester) async {
    final container = await open(tester);
    expect(find.byType(WelcomeScreen), findsOneWidget);
    await tester.tap(find.text('Başla'));
    await tester.pumpAndSettle();
    expect(find.byType(LevelScreen), findsOneWidget);
    await tester.tap(find.text('Başlangıç'));
    await tester.pump();
    await tester.tap(find.text('Devam et'));
    await tester.pumpAndSettle();
    expect(find.byType(GoalScreen), findsOneWidget);
    await tester.tap(find.text('Okumaya başla'));
    await tester.pumpAndSettle();
    expect(storyOpen(tester), 'story-1');
    expect(container.read(readerProfileProvider), const ReaderProfile(level: 'A1', dailyGoalMinutes: 10));
    final database = container.read(databaseProvider);
    final events = await database.select(database.events).get();
    expect(events.first.payload, const OnboardingCompleted(level: 'A1', dailyGoalMinutes: 10).payload);
    expect(events.where((event) => event.type == EventType.onboardingCompleted), hasLength(1));
    await tester.tap(find.byTooltip('Kapat'));
    await tester.pumpAndSettle();
    expect(storyOpen(tester), isNull);
    expect(find.byType(LibraryScreen), findsOneWidget);
    expect(find.byType(StoryRow), findsWidgets);
    expect(find.byType(WelcomeScreen, skipOffstage: false), findsNothing, reason: 'the welcome is not below it');
  });

  testWidgets('the way back from the first story leads to the stories, not out of the app', (tester) async {
    await open(tester);
    await answerUpToGoal(tester);
    await tester.tap(find.text('Okumaya başla'));
    await tester.pumpAndSettle();
    expect(storyOpen(tester), 'story-1');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(storyOpen(tester), isNull);
    expect(find.byType(LibraryScreen), findsOneWidget);
  });

  testWidgets('a first story that is not on the phone is fetched, and the button shows that it works', (tester) async {
    final semantics = tester.ensureSemantics();
    final catalog = content.stories(2);
    final seed = seedFrom(content, catalog);
    final container = await openApp(tester, content, seed: seed, newcomer: true);
    // The phone has lost what travelled inside the app.
    await container.read(storedStoriesProvider).removeAll();
    await answerUpToGoal(tester);
    final answer = Completer<void>();
    content.hold = answer.future;
    await tester.tap(find.text('Okumaya başla'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final button = tester.widget<AppButton>(find.byType(AppButton));
    expect(button.busyLabel, 'Hazırlanıyor');
    expect(find.bySemanticsLabel('Hazırlanıyor'), findsOneWidget);
    expect(find.byType(GoalScreen), findsOneWidget, reason: 'nothing is written down before the story is there');
    expect(container.read(readerProfileProvider).isWelcomed, isFalse);
    answer.complete();
    await tester.pumpAndSettle();
    expect(storyOpen(tester), 'story-1');
    semantics.dispose();
  });

  testWidgets('without its first story the stories open, and nothing is said', (tester) async {
    final catalog = content.stories(2);
    final seed = seedFrom(content, catalog);
    final container = await openApp(tester, content, seed: seed, newcomer: true);
    await container.read(storedStoriesProvider).removeAll();
    content.broken = DioExceptionType.connectionError;
    await answerUpToGoal(tester);
    await tester.tap(find.text('Okumaya başla'));
    await tester.pumpAndSettle();
    expect(storyOpen(tester), isNull);
    expect(find.byType(LibraryScreen), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(container.read(readerProfileProvider).isWelcomed, isTrue);
  });

  testWidgets('a reader who is made welcome elsewhere begins in the library', (tester) async {
    final container = await open(tester);
    await answerUpToGoal(tester);
    await welcome(container);
    await tester.pumpAndSettle();
    expect(storyOpen(tester), isNull);
    expect(find.byType(LibraryScreen), findsOneWidget);
  });

  testWidgets('writes down the goal that was chosen, and once', (tester) async {
    final container = await open(tester);
    await tester.tap(find.text('Başla'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Başlangıç'));
    await tester.pump();
    await tester.tap(find.text('Devam et'));
    await tester.pumpAndSettle();
    expect(tester.widget<SelectBox>(find.widgetWithText(SelectBox, '10 dakika')).selected, isTrue);
    await tester.tap(find.text('20 dakika'));
    await tester.pump();
    await tester.tap(find.text('Okumaya başla'));
    await tester.tap(find.text('Okumaya başla'));
    await tester.pumpAndSettle();
    expect(container.read(readerProfileProvider).dailyGoalMinutes, 20);
    final database = container.read(databaseProvider);
    final events = await database.select(database.events).get();
    expect(events.where((event) => event.type == EventType.onboardingCompleted), hasLength(1));
    // The first story has opened, once.
    expect(events.where((event) => event.type == EventType.storyOpened), hasLength(1));
  });

  testWidgets('an answer that cannot be written down is said, and can be given again', (tester) async {
    final container = await open(tester);
    await tester.tap(find.text('Başla'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Başlangıç'));
    await tester.pump();
    await tester.tap(find.text('Devam et'));
    await tester.pumpAndSettle();
    final database = container.read(databaseProvider);
    await database.customStatement('ALTER TABLE events RENAME TO away');
    await tester.tap(find.text('Okumaya başla'));
    await tester.pumpAndSettle();
    expect(find.text('Kaydedilemedi. Yeniden dene.'), findsOneWidget);
    expect(find.byType(GoalScreen), findsOneWidget);
    expect(tester.widget<AppButton>(find.byType(AppButton)).busyLabel, isNull, reason: 'the button is itself again');
    await database.customStatement('ALTER TABLE away RENAME TO events');
    await tester.tap(find.text('Okumaya başla'));
    await tester.pumpAndSettle();
    expect(storyOpen(tester), 'story-1');
    expect(find.byType(GoalScreen, skipOffstage: false), findsNothing, reason: 'the welcome is over');
  });

  testWidgets('who has been through it does not see it again', (tester) async {
    await openApp(tester, content..publish(content.stories(1)));
    expect(find.byType(WelcomeScreen), findsNothing);
    expect(find.byType(LibraryScreen), findsOneWidget);
  });

  testWidgets('the way back leads to the step before, which remembers what was chosen', (tester) async {
    await open(tester);
    expect(find.byTooltip('Geri'), findsNothing);
    await tester.tap(find.text('Başla'));
    await tester.pumpAndSettle();
    expect(tester.widget<AppButton>(find.byType(AppButton)).onPressed, isNull);
    await tester.tap(find.text('Başlangıç'));
    await tester.pump();
    await tester.tap(find.text('Devam et'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.widget<SelectBox>(find.byType(SelectBox).first).selected, isTrue);
    await tester.tap(find.byTooltip('Geri'));
    await tester.pumpAndSettle();
    expect(find.byType(WelcomeScreen), findsOneWidget);
  });

  testWidgets('each step says to those who do not see the line which of how many it is', (tester) async {
    await open(tester);
    expect(find.bySemanticsLabel('3 adımdan 1.'), findsOneWidget);
    await tester.tap(find.text('Başla'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('3 adımdan 2.'), findsOneWidget);
    await tester.tap(find.text('Başlangıç'));
    await tester.pump();
    await tester.tap(find.text('Devam et'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('3 adımdan 3.'), findsOneWidget);
  });

  testWidgets('a level without stories is not offered', (tester) async {
    await open(tester);
    await tester.tap(find.text('Başla'));
    await tester.pumpAndSettle();
    expect([for (final chip in tester.widgetList<LevelChip>(find.byType(LevelChip))) chip.code], ['A1']);
    expect(find.text('This is Deniz. Deniz is new here.'), findsOneWidget);
  });

  testWidgets('an app without stories inside asks the server, and says when that is not possible', (tester) async {
    content.broken = DioExceptionType.connectionError;
    await openApp(tester, content, newcomer: true);
    await tester.tap(find.text('Başla'));
    await tester.pumpAndSettle();
    expect(find.text('Hikâyeler yüklenemedi'), findsOneWidget);
    content
      ..broken = null
      ..publish(content.stories(1));
    await tester.tap(find.text('Yeniden dene'));
    await tester.pumpAndSettle();
    expect(find.byType(SelectBox), findsOneWidget);
  });

  group('the sentence of the first screen', () {
    TokenRef? marked(WidgetTester tester) => tester.widget<SentenceText>(find.byType(SentenceText)).activeToken.value;

    testWidgets('is read word by word and begins anew', (tester) async {
      await open(tester, still: false);
      await tester.pump();
      final sentence = tester.widget<LiveSentence>(find.byType(LiveSentence)).sentence;
      expect((sentence.text, sentence.translation), ('Deniz gets on the bus.', 'Deniz otobüse biner.'));
      for (var word = 0; word < sentence.tokens.length; word++) {
        expect(marked(tester)?.token, word);
        await tester.pump(LiveSentence.perWord);
      }
      expect(marked(tester)?.token, sentence.tokens.length - 1, reason: 'it rests at the end');
      await tester.pump(LiveSentence.atTheEnd);
      expect(marked(tester)?.token, 0);
    });

    testWidgets('stands still for those who do not want movement', (tester) async {
      await open(tester);
      await tester.pump(const Duration(seconds: 5));
      expect(marked(tester)?.token, 0);
    });
  });

  testOnPhones('every step is a good screen', (tester) async {
    final container = await open(tester);
    await expectGoodScreen(tester, container, 'onboarding_welcome');
    await tester.tap(find.text('Başla'));
    await tester.pumpAndSettle();
    await expectGoodScreen(tester, container, 'onboarding_level');
    await tester.tap(find.text('Başlangıç'));
    await tester.pump();
    await tester.tap(find.text('Devam et'));
    await tester.pumpAndSettle();
    await expectGoodScreen(tester, container, 'onboarding_goal');
  });
}
