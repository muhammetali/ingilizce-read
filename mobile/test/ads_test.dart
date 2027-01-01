import 'dart:async';
import 'dart:io';

import 'package:api_client/api_client.dart';
import 'package:clock/clock.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/app/paths.dart';
import 'package:litline/app/router.dart';
import 'package:litline/core/config/remote_config.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/database/database.dart' hide StoryRow;
import 'package:litline/core/database/tables.dart' show EventType;
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/features/ads/application/ad_history.dart';
import 'package:litline/features/ads/application/ad_network.dart';
import 'package:litline/features/ads/application/ads.dart';
import 'package:litline/features/ads/presentation/ad_place.dart';
import 'package:litline/features/library/presentation/library_screen.dart';
import 'package:litline/features/quiz/presentation/question_page.dart';
import 'package:litline/features/quiz/presentation/result_page.dart';
import 'package:litline/features/reader/presentation/reader_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/ads.dart';
import 'support/app.dart';
import 'support/device.dart';
import 'support/fake_content.dart';
import 'support/quiz_story.dart';
import 'support/screens.dart';

void main() {
  late FakeContent content;
  late FakeDevice device;
  setUp(() {
    content = FakeContent();
    device = FakeDevice();
  });
  FakeAds ads() => device.ads;

  // Limits of its own: this is about what the app makes of them. Those it comes with are in ad_rules_test.dart.
  const on = RemoteConfig(
    adsEnabled: true,
    interstitialMinIntervalS: 600,
    interstitialMinStories: 2,
    nativeAdFirstRow: 6,
    nativeAdEveryRows: 12,
  );

  Future<void> finish(ProviderContainer container, {int times = 1, String story = 'story-1'}) async {
    for (var i = 0; i < times; i++) {
      await container.read(eventLogProvider).append(StoryCompleted(story, mode: ReadingMode.listen, seconds: 60));
    }
  }

  /// Opens the app of a reader who has finished [finished] stories, with [config] from the server.
  Future<ProviderContainer> open(
    WidgetTester tester, {
    int finished = 2,
    RemoteConfig config = on,
    int stories = 8,
    bool newcomer = false,
  }) async {
    content.publish(content.stories(stories, layers: quizStory()));
    final container = await openApp(tester, content, device: device, newcomer: newcomer);
    await container.read(remoteConfigStoreProvider).save(config);
    await finish(container, times: finished);
    await tester.pumpAndSettle();
    return container;
  }

  /// Reads story [number] to its end, as far as the ads are concerned, and opens its questions the way the reader does.
  Future<void> openQuiz(WidgetTester tester, ProviderContainer container, {int number = 1}) async {
    final brought = container.read(storyOpenerProvider).bring('story-$number');
    await tester.pumpAndSettle();
    await brought;
    unawaited(container.read(routerProvider).push(Paths.toReader('story-$number')));
    await tester.pumpAndSettle();
    await finish(container, story: 'story-$number');
    await tester.pumpAndSettle();
    tester.widget<ReaderScreen>(find.byType(ReaderScreen)).onQuiz();
    await tester.pumpAndSettle();
    expect(find.byType(QuestionPage), findsOneWidget);
  }

  Future<void> answerAll(WidgetTester tester) async {
    while (find.byType(QuestionPage).evaluate().isNotEmpty) {
      final quiz = tester.widget<QuestionPage>(find.byType(QuestionPage)).quiz;
      final choice = find.byType(ChoiceOption).at(quiz.item.answer);
      await tester.ensureVisible(choice);
      await tester.tap(choice);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Devam et'));
      await tester.pumpAndSettle();
    }
    expect(find.byType(ResultPage), findsOneWidget);
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  test('a story that is gone through once more without its translations is one finished story', () async {
    final container = appContainer(content);
    final log = container.read(eventLogProvider);
    Future<int> finished() async =>
        (await container.read(adHistoryProvider).watch(isFirstSession: false).first).finished;
    expect(await finished(), 0);
    await log.append(const StoryCompleted('story-1', mode: ReadingMode.listen, seconds: 60));
    await log.append(const StoryCompleted('story-1', mode: ReadingMode.reread, seconds: 40));
    expect(await finished(), 1);
    // Another day it is listened to again.
    await log.append(const StoryCompleted('story-1', mode: ReadingMode.listen, seconds: 60));
    expect(await finished(), 2);
  });

  group('nothing of the ad network is touched', () {
    Future<void> useApp(WidgetTester tester, ProviderContainer container) async {
      await openQuiz(tester, container);
      await answerAll(tester);
      await tap(tester, 'Kütüphaneye dön');
      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(find.byType(AdPlace), findsNothing);
      expect((ads().consents, ads().starts, ads().covers.length, ads().cards.length), (0, 0, 0, 0));
    }

    testWidgets('while ads are switched off', (tester) async {
      useLongPhone(tester);
      await useApp(tester, await open(tester, finished: 20, config: const RemoteConfig()));
    });

    testWidgets('during the first two stories', (tester) async {
      useLongPhone(tester);
      await useApp(tester, await open(tester, finished: 0));
    });

    testWidgets('in the first session, however long it is', (tester) async {
      useLongPhone(tester);
      final container = await open(tester, finished: 0, newcomer: true);
      await welcome(container);
      await finish(container, times: 9);
      await tester.pumpAndSettle();
      await useApp(tester, container);
    });
  });

  group('between two stories', () {
    testWidgets('an ad comes after the result, and then the next story', (tester) async {
      final container = await open(tester);
      await openQuiz(tester, container);
      expect(ads().covers.single.isShown, isFalse, reason: 'it is fetched, and nobody is disturbed');
      await answerAll(tester);
      expect(ads().covers.single.isShown, isFalse);
      await tap(tester, 'Sıradaki hikâye');
      final ad = ads().covers.single;
      expect(ad.isShown, isTrue);
      expect(find.byType(ReaderScreen), findsNothing, reason: 'nothing goes on behind the ad');
      ad.close();
      await tester.pumpAndSettle();
      expect(find.byType(ReaderScreen), findsOneWidget);
      expect(ad.isDisposed, isTrue);
    });

    testWidgets('a second tap while the ad comes up does not open the next story behind it', (tester) async {
      final container = await open(tester);
      await openQuiz(tester, container);
      await answerAll(tester);
      await tester.tap(find.text('Sıradaki hikâye'));
      await tester.tap(find.text('Sıradaki hikâye'));
      await tester.pumpAndSettle();
      final ad = ads().covers.single;
      expect(ad.isShown, isTrue);
      expect(find.byType(ReaderScreen), findsNothing, reason: 'nothing goes on behind the ad');
      ad.close();
      await tester.pumpAndSettle();
      expect(tester.widget<ReaderScreen>(find.byType(ReaderScreen)).storyId, 'story-2');
      final database = container.read(databaseProvider);
      final opened = [
        for (final event in await database.select(database.events).get())
          if (event.type == EventType.storyOpened && event.storyId == 'story-2') event,
      ];
      expect(opened, hasLength(1), reason: 'the next story is opened once');
    });

    testWidgets('an ad that never says it is over does not keep the reader for ever', (tester) async {
      final container = await open(tester);
      await openQuiz(tester, container);
      await answerAll(tester);
      await tap(tester, 'Sıradaki hikâye');
      final ad = ads().covers.single;
      expect(ad.isShown, isTrue);
      await tester.pump(Ads.longestAd - const Duration(seconds: 1));
      expect(find.byType(ReaderScreen), findsNothing);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.byType(ReaderScreen), findsOneWidget);
      expect(ad.isDisposed, isTrue);
    });

    testWidgets('the next one comes after enough stories and minutes', (tester) async {
      var now = DateTime(2027, 1, 5, 20);
      await withClock(Clock(() => now), () async {
        final container = await open(tester);

        /// How many ads the reader has seen after one more story.
        Future<int> read() async {
          await openQuiz(tester, container);
          await answerAll(tester);
          await tap(tester, 'Kütüphaneye dön');
          for (final ad in ads().covers.where((ad) => ad.isShown && !ad.isDisposed)) {
            ad.close();
          }
          await tester.pumpAndSettle();
          expect(find.byType(LibraryScreen), findsOneWidget);
          return ads().covers.length;
        }

        expect(await read(), 1);
        now = now.add(const Duration(minutes: 11));
        expect(await read(), 1, reason: 'only one story since');
        expect(await read(), 2);
        now = now.add(const Duration(minutes: 5));
        expect(await read(), 2);
        expect(await read(), 2, reason: 'only five minutes since');
      });
    });

    testWidgets('it is remembered when the app is closed', (tester) async {
      final container = await open(tester);
      await openQuiz(tester, container);
      await answerAll(tester);
      await tap(tester, 'Kütüphaneye dön');
      final last = await container
          .read(databaseProvider)
          .select(container.read(databaseProvider).lastInterstitial)
          .getSingle();
      expect(last.storiesFinished, 3);
      // The test leaves nothing on the screen: an ad that stays is waited for, for a while.
      ads().covers.single.close();
      await tester.pumpAndSettle();
    });

    testWidgets('there is none for whoever leaves without the questions', (tester) async {
      final container = await open(tester);
      await openQuiz(tester, container);
      await tester.tap(find.byTooltip('Kapat'));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(ads().covers.single.isShown, isFalse);
    });

    for (final (reason, prepare) in [
      ('has none', (FakeAds ads) => ads.isEmpty = true),
      ('is broken', (FakeAds ads) => ads.isBroken = true),
      ('is slow', (FakeAds ads) => ads.hold = Completer()),
    ]) {
      testWidgets('nobody waits when the network $reason', (tester) async {
        prepare(ads());
        final container = await open(tester);
        await openQuiz(tester, container);
        await answerAll(tester);
        await tap(tester, 'Sıradaki hikâye');
        expect(find.byType(ReaderScreen), findsOneWidget);
        expect(ads().covers, isEmpty);
      });
    }

    testWidgets('an ad that has waited too long is not shown', (tester) async {
      var now = DateTime(2027, 1, 5, 20);
      await withClock(Clock(() => now), () async {
        final container = await open(tester);
        await openQuiz(tester, container);
        now = now.add(const Duration(hours: 1));
        await answerAll(tester);
        await tap(tester, 'Sıradaki hikâye');
        expect(find.byType(ReaderScreen), findsOneWidget);
        expect(ads().covers.single.isShown, isFalse);
      });
    });
  });

  group('where the reader has to be asked first', () {
    const Consent asked = (allowsAds: true, isOpen: false, canBeChanged: true);
    setUp(() => ads().allowed = (allowsAds: false, isOpen: true, canBeChanged: false));

    testWidgets('the question comes after a story and before the first ad', (tester) async {
      useLongPhone(tester);
      final container = await open(tester);
      expect(find.byType(AdPlace), findsNothing);
      await openQuiz(tester, container);
      final question = ads().questions.single;
      await answerAll(tester);
      expect(question.isShown, isFalse);
      await tap(tester, 'Kütüphaneye dön');
      expect(question.isShown, isTrue);
      expect((ads().starts, ads().covers.length, ads().cards.length), (0, 0, 0));

      ads().allowed = asked;
      question.close();
      await tester.pumpAndSettle();
      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(question.isDisposed, isTrue);
      expect(ads().covers, isEmpty, reason: 'one thing at a time');
      expect(find.byType(AdPlace), findsOneWidget);

      await openQuiz(tester, container);
      expect(ads().questions, hasLength(1), reason: 'they are asked once');
      expect(ads().covers, hasLength(1));
    });

    /// The server changes one of its limits. The gate that was asked a moment ago is not the gate of the app any more.
    Future<void> changeTheRules(WidgetTester tester, ProviderContainer container) async {
      const other = RemoteConfig(
        adsEnabled: true,
        interstitialMinIntervalS: 600,
        interstitialMinStories: 2,
        nativeAdFirstRow: 5,
        nativeAdEveryRows: 12,
      );
      await container.read(remoteConfigStoreProvider).save(other);
      await tester.pumpAndSettle();
    }

    testWidgets('the reader goes on after the question although the rules have changed meanwhile', (tester) async {
      useLongPhone(tester);
      final container = await open(tester);
      await openQuiz(tester, container);
      final question = ads().questions.single;
      await answerAll(tester);
      await tap(tester, 'Kütüphaneye dön');
      expect(question.isShown, isTrue);
      await changeTheRules(tester, container);
      final before = ads().consents;
      ads().allowed = asked;
      question.close();
      await tester.pumpAndSettle();
      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(ads().consents, before + 1, reason: 'what holds now is asked for anew');
    });

    testWidgets('a question that never says it is answered does not keep the reader for ever', (tester) async {
      useLongPhone(tester);
      final container = await open(tester);
      await openQuiz(tester, container);
      final question = ads().questions.single;
      await answerAll(tester);
      await tap(tester, 'Kütüphaneye dön');
      expect(question.isShown, isTrue);
      await tester.pump(Ads.longestQuestion - const Duration(seconds: 1));
      expect(find.byType(ResultPage), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryScreen), findsOneWidget);
    });

    testWidgets('nobody waits for the question, and without an answer there are no ads', (tester) async {
      useLongPhone(tester);
      ads().hold = Completer();
      final container = await open(tester);
      await openQuiz(tester, container);
      await answerAll(tester);
      await tap(tester, 'Kütüphaneye dön');
      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(find.byType(AdPlace), findsNothing);
      expect(ads().starts, 0);
    });

    testWidgets('the answer can be changed in the settings', (tester) async {
      ads().allowed = asked;
      final container = await open(tester);
      unawaited(container.read(routerProvider).push(Paths.settings));
      await tester.pumpAndSettle();
      final row = find.text('Reklam tercihleri');
      await tester.scrollUntilVisible(row, 100);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect((ads().changes, ads().consents), (1, 2), reason: 'what holds now is asked for anew');
    });

    testWidgets('a changed answer is asked for anew although the rules have changed meanwhile', (tester) async {
      ads().allowed = asked;
      final container = await open(tester);
      unawaited(container.read(routerProvider).push(Paths.settings));
      await tester.pumpAndSettle();
      final row = find.text('Reklam tercihleri');
      await tester.scrollUntilVisible(row, 100);
      final answering = ads().answering = Completer();
      await tester.tap(row);
      await tester.pumpAndSettle();
      await changeTheRules(tester, container);
      final before = ads().consents;
      answering.complete();
      await tester.pumpAndSettle();
      expect((ads().changes, ads().consents), (1, before + 1));
    });

    testWidgets('elsewhere the settings do not speak of it', (tester) async {
      useLongPhone(tester);
      ads().allowed = (allowsAds: true, isOpen: false, canBeChanged: false);
      final container = await open(tester);
      unawaited(container.read(routerProvider).push(Paths.settings));
      await tester.pumpAndSettle();
      expect(find.text('Hakkında'), findsOneWidget);
      expect(find.text('Reklam tercihleri'), findsNothing);
    });
  });

  group('in the library', () {
    /// What stands in the list, from the first unit on.
    List<String> rows(WidgetTester tester) => [
      for (final element in find.byWidgetPredicate((widget) => widget is StoryRow || widget is AdPlace).evaluate())
        switch (element.widget) {
          StoryRow(:final order) => '$order',
          _ => 'ad',
        },
    ].skip(1).toList();

    testWidgets('the ad stands under the sixth story', (tester) async {
      useLongPhone(tester);
      await open(tester);
      expect(rows(tester), ['1', '2', '3', '4', '5', '6', 'ad', '7', '8']);
    });

    testWidgets('it takes no room before it is there, and none when there is none', (tester) async {
      ads().isEmpty = true;
      await open(tester);
      final list = find.byType(ListView);
      await tester.drag(list, const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(AdPlace)).height, 0);
    });

    testWidgets('it comes in below what the reader sees', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 700);
      addTearDown(tester.view.reset);
      await open(tester);
      expect(ads().cards, hasLength(1));
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(AdPlace)).height, greaterThan(100));
      expect(find.byKey(ads().cards.single.key), findsOneWidget);
    });

    testWidgets('what is on the screen is never pushed away', (tester) async {
      useLongPhone(tester);
      ads().hold = Completer();
      await open(tester);
      final before = tester.getTopLeft(find.byType(StoryRow).last);
      ads().hold!.complete();
      await tester.pumpAndSettle();
      expect(ads().cards, hasLength(1));
      expect(tester.getTopLeft(find.byType(StoryRow).last), before);
      expect(tester.getSize(find.byType(AdPlace)).height, 0);
    });

    testWidgets('it follows the paper of the app', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 700);
      addTearDown(tester.view.reset);
      final container = await open(tester);
      await container.read(preferencesStoreProvider).choose(Choice.theme, PaperTheme.night);
      await tester.pumpAndSettle();
      final [old, now] = ads().cards;
      expect(old.isDisposed, isTrue);
      expect(now.look.options, containsPair('paper', AppColors.night.paper.toARGB32()));
      expect(now.look.options, containsPair('label', 'Reklam'));
    });

    testWidgets('both phones draw it from just what the app tells them', (tester) async {
      await open(tester);
      final told = ads().cards.last.look.options.keys.toSet();
      final name = RegExp(r'(?:look\.\w+\(|(?:size|color)(?:: | = ))"(\w+)"');
      for (final drawer in [
        'android/app/src/main/kotlin/com/fixmob/litline/AdCardFactory.kt',
        'ios/Runner/AdCardFactory.swift',
      ]) {
        final asked = {for (final match in name.allMatches(File(drawer).readAsStringSync())) match[1]!};
        expect(asked, told, reason: drawer);
      }
    });
  });
}
