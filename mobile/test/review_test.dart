import 'dart:async';
import 'dart:math';

import 'package:api_client/api_client.dart';
import 'package:clock/clock.dart';
import 'package:design_system/design_system.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/app/paths.dart';
import 'package:litline/app/router.dart';
import 'package:litline/core/config/remote_config.dart';
import 'package:litline/core/content/stored_stories.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/tables.dart' show EventType;
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/local_day.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/progress/review_scheduler.dart';
import 'package:litline/core/widgets/word_list.dart';
import 'package:litline/core/widgets/appearing.dart';
import 'package:litline/core/widgets/marked_word.dart';
import 'package:litline/features/library/presentation/library_screen.dart';
import 'package:litline/features/review/application/review_session.dart';
import 'package:litline/features/review/application/review_words.dart';
import 'package:litline/features/review/presentation/review_screen.dart';
import 'package:litline/features/review/presentation/review_session_screen.dart';

import 'support/app.dart';
import 'support/device.dart';
import 'support/fake_content.dart';
import 'support/phone.dart';
import 'support/quiz_story.dart';
import 'support/screens.dart';

/// The reader looks up [word], which stands alone in its sentence unless [sentence] says otherwise.
WordTapped look(
  String word, {
  String? here,
  String? general,
  String pos = 'NOUN',
  String story = 'story-1',
  int index = 0,
  String? sentence,
}) {
  final text = sentence ?? '$word.';
  final start = text.indexOf(word);
  return WordTapped(
    story,
    sentence: index,
    token: 0,
    word: MetWord(
      lexeme: '$word|$pos',
      sentence: index,
      token: 0,
      sentenceText: text,
      tokenStart: start,
      tokenEnd: start + word.length,
      contextGloss: here ?? '[$word]',
      lexemeGloss: general ?? here ?? '[$word]',
    ),
  );
}

/// Writes the events down as if they had happened [days] ago.
Future<void> ago(ProviderContainer container, int days, List<ProgressEvent> events) => withClock(
  Clock.fixed(clock.now().subtract(Duration(days: days))),
  () => container.read(eventLogProvider).appendAll(events),
);

/// Puts the story on the phone. The network of the tests answers while time passes.
Future<void> bring(WidgetTester tester, ProviderContainer container) async {
  final brought = container.read(storyOpenerProvider).bring('story-1');
  await tester.pumpAndSettle();
  await brought;
}

void main() {
  /// The words that were looked up [before], by how many days ago that was.
  Future<ProviderContainer> openReview(
    WidgetTester tester, {
    FakeContent? content,
    Map<int, List<ProgressEvent>> before = const {},
    FakeDevice? device,
    Disk? disk,
    Future<void> Function(ProviderContainer container)? prepare,
  }) async {
    final container = await openApp(tester, content ?? (FakeContent()..publish(catalog())), device: device, disk: disk);
    for (final MapEntry(key: days, value: events) in before.entries) {
      await ago(container, days, events);
    }
    await prepare?.call(container);
    await tester.tap(find.descendant(of: tabs, matching: find.text('Tekrar')));
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<List<LexemeStateRow>> words(ProviderContainer container) =>
      container.read(databaseProvider).select(container.read(databaseProvider).lexemeState).get();

  /// Three words of one kind: enough for each to have two wrong meanings.
  final three = [
    look('bus', sentence: 'The bus is late.', here: 'otobüs', general: 'otobüs, araç'),
    look('ticket', here: 'bilet'),
    look('way', here: 'yol'),
  ];

  group('what is asked', () {
    LexemeStateRow row(String lexeme, String? due, {int hour = 0}) => LexemeStateRow(
      course: course,
      lexeme: lexeme,
      box: due == null ? BoxScheduler.learned : 1,
      dueDay: due == null ? null : LocalDay.stored(due),
      tapCount: 1,
      wrongCount: 0,
      storyId: 's',
      sentenceIndex: 0,
      tokenIndex: 0,
      sentenceText: lexeme,
      tokenStart: 0,
      tokenEnd: 1,
      contextGloss: '',
      lexemeGloss: '',
      firstSeenAt: DateTime.utc(2027, 1, 1, hour),
    );
    const today = LocalDay.stored('2027-01-10');
    List<String> asked(List<LexemeStateRow> words, {int atMost = 30}) => [
      for (final word in wordsToAsk(words, today, atMost: atMost)) word.lexeme,
    ];

    test('are the words whose day has come, first those that have waited longest', () {
      expect(
        asked([
          row('today', '2027-01-10'),
          row('tomorrow', '2027-01-11'),
          row('learned', null),
          row('long ago', '2026-12-31'),
          row('later that day', '2027-01-09', hour: 2),
          row('yesterday', '2027-01-09', hour: 1),
        ]),
        ['long ago', 'yesterday', 'later that day', 'today'],
      );
    });

    test('are never more than the reader can do in a day', () {
      final many = [for (var i = 0; i < 9; i++) row('word $i', '2027-01-10', hour: i)];
      expect(asked(many, atMost: 4), ['word 0', 'word 1', 'word 2', 'word 3']);
      expect(asked(many, atMost: 0), isEmpty);
      expect(asked(many, atMost: -3), isEmpty);
    });
  });

  group('the tab', () {
    testWidgets('has what waits today beside the groups of the words, in a window with room for two columns', (
      tester,
    ) async {
      useTabletOnItsSide(tester);
      await openReview(tester, before: {1: three});
      final start = tester.getRect(find.widgetWithText(AppButton, 'Tekrara başla'));
      final groups = tester.getRect(find.text('Kelimelerin'));
      expect(groups.left, greaterThan(start.right));
      expect(groups.top, lessThan(start.top));
      // The first line of either column is at the same height: the number of today, and the title of the groups.
      expect(groups.top, moreOrLessEquals(tester.getRect(find.text('3').first).top, epsilon: 24));
    });

    testWidgets('has them one below the other on a phone', (tester) async {
      await openReview(tester, before: {1: three});
      final start = tester.getRect(find.widgetWithText(AppButton, 'Tekrara başla'));
      final groups = tester.getRect(find.text('Kelimelerin'));
      expect(groups.left, start.left);
      expect(groups.top, start.bottom + Space.x10);
    });

    testWidgets('without a word says how one comes there, and leads to the library', (tester) async {
      await openReview(tester);
      expect(find.text('Henüz kelimen yok'), findsOneWidget);
      await tapText(tester, 'Kütüphaneye git');
      expect(find.byType(LibraryScreen), findsOneWidget);
    });

    testWidgets('counts the words in their groups, and says that new ones are asked tomorrow', (tester) async {
      final semantics = tester.ensureSemantics();
      await openReview(
        tester,
        before: {
          0: [look('bus'), look('ticket'), look('bus')],
        },
      );
      expect(find.text('Henüz kelimen yok'), findsNothing);
      expect(find.text('Bugünlük bu kadar.'), findsOneWidget);
      expect(find.text('Yarın 2 kelime seni bekliyor.'), findsOneWidget);
      expect(find.text('Tekrara başla'), findsNothing);
      expect(find.bySemanticsLabel('Yeni\n2'), findsOneWidget);
      for (final other in ['Öğreniliyor', 'Sağlam', 'Öğrenildi']) {
        expect(find.bySemanticsLabel('$other\n0'), findsOneWidget);
      }
      semantics.dispose();
    });

    testWidgets('says how many words wait today', (tester) async {
      final semantics = tester.ensureSemantics();
      await openReview(
        tester,
        before: {
          5: three.sublist(0, 2),
          1: three.sublist(2),
          0: [look('rain')],
        },
      );
      expect(find.bySemanticsLabel('3\nkelime bugün seni bekliyor'), findsOneWidget);
      expect(find.text('Tekrara başla'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('says nothing of tomorrow when no word is asked then', (tester) async {
      await openReview(
        tester,
        before: {
          1: three.sublist(0, 1),
          0: [const ReviewAnswered(lexeme: 'bus|NOUN', correct: true)],
        },
      );
      expect(find.text('Bugünlük bu kadar.'), findsOneWidget);
      expect(find.textContaining('Yarın'), findsNothing);
    });

    testWidgets('spreads what has piled up over several days', (tester) async {
      final container = await openReview(
        tester,
        before: {
          9: [for (var i = 0; i < 5; i++) look('word$i')],
        },
        prepare: (container) => container.read(remoteConfigStoreProvider).save(const RemoteConfig(reviewDailyLimit: 3)),
      );
      Review review() => container.read(reviewProvider).requireValue;
      expect(find.text('3'), findsOneWidget);
      expect((review().today.length, review().tomorrow), (3, 3));
      for (final word in review().today) {
        await container.read(eventLogProvider).append(ReviewAnswered(lexeme: word.lexeme, correct: true));
      }
      await tester.pumpAndSettle();
      expect(find.text('Bugünlük bu kadar.'), findsOneWidget);
      expect(find.text('Yarın 2 kelime seni bekliyor.'), findsOneWidget);
    });

    testWidgets('says so when the words cannot be read', (tester) async {
      await openReview(
        tester,
        prepare: (container) => container.read(databaseProvider).customStatement('DROP TABLE lexeme_state'),
      );
      expect(find.text('Kelimelerin açılamadı'), findsOneWidget);
    });

    testWidgets('reads the words again when the reader asks for that', (tester) async {
      final container = await openReview(
        tester,
        prepare: (container) =>
            container.read(databaseProvider).customStatement('ALTER TABLE lexeme_state RENAME TO out_of_reach'),
      );
      await container.read(databaseProvider).customStatement('ALTER TABLE out_of_reach RENAME TO lexeme_state');
      await tester.tap(find.widgetWithText(AppButton, 'Yeniden dene'));
      await tester.pumpAndSettle();
      expect(find.text('Kelimelerin açılamadı'), findsNothing);
      expect(find.text('Henüz kelimen yok'), findsOneWidget);
    });

    testWidgets('shows how large each group is among all words', (tester) async {
      final container = await openReview(
        tester,
        before: {
          0: [look('bus'), look('ticket'), look('way'), look('rain')],
        },
      );
      final database = container.read(databaseProvider);
      await (database.update(database.lexemeState)..where((word) => word.lexeme.equals('bus|NOUN'))).write(
        LexemeStateCompanion(box: Value(BoxScheduler.learned), dueDay: const Value(null)),
      );
      await tester.pumpAndSettle();
      expect(
        [for (final line in tester.widgetList<ProgressLine>(find.byType(ProgressLine))) line.value],
        [0.75, 0, 0, 0.25],
      );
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

  group('the session', () {
    testWidgets('asks each word once, says what it means, and in the end how it went', (tester) async {
      final container = await openReview(tester, before: {1: three});
      await tapText(tester, 'Tekrara başla');
      expect(find.text('1 / 3'), findsOneWidget);
      expect(find.byType(ChoiceOption), findsNWidgets(3));
      for (final meaning in ['otobüs', 'bilet', 'yol']) {
        expect(find.widgetWithText(ChoiceOption, meaning), findsOneWidget);
      }
      expect(find.text('Devam et'), findsNothing);

      await tapText(tester, 'otobüs');
      expect(tester.widget<ChoiceOption>(find.widgetWithText(ChoiceOption, 'otobüs')).state, ChoiceState.correct);
      // What it means in general stands below.
      expect(find.text('bus'), findsOneWidget);
      expect(find.text('otobüs, araç'), findsOneWidget);
      await tapText(tester, 'Devam et');

      expect(find.text('2 / 3'), findsOneWidget);
      await tapText(tester, 'yol');
      expect(tester.widget<ChoiceOption>(find.widgetWithText(ChoiceOption, 'yol')).state, ChoiceState.wrong);
      expect(tester.widget<ChoiceOption>(find.widgetWithText(ChoiceOption, 'bilet')).state, ChoiceState.correct);
      await tapText(tester, 'Devam et');
      await tapText(tester, 'yol');
      await tapText(tester, 'Devam et');

      expect(find.text('3 kelime tekrar ettin.'), findsOneWidget);
      expect(find.text('2 tanesini bildin.'), findsOneWidget);
      expect(tester.widget<ProgressLine>(find.byType(ProgressLine)).value, closeTo(2 / 3, 0.001));
      // Only the one that was not known, with what it means.
      expect(find.text('Yarın yeniden sorulacaklar'), findsOneWidget);
      expect(tester.widget<WordList>(find.byType(WordList)).words, [(word: 'ticket', gloss: 'bilet')]);
      await tapText(tester, 'Bitir');
      expect(find.byType(ReviewScreen), findsOneWidget);
      // The wrong one comes back tomorrow, the others the day after.
      expect(find.text('Yarın 1 kelime seni bekliyor.'), findsOneWidget);
      expect(
        {for (final word in await words(container)) word.lexeme: word.box},
        {'bus|NOUN': 2, 'ticket|NOUN': 1, 'way|NOUN': 2},
      );
      expect(container.read(reviewProvider).requireValue.today, isEmpty, reason: 'no word is asked twice on one day');
    });

    testWidgets('lets what an answer brings be seen coming, and the next card as well', (tester) async {
      double strength(Finder what) => tester
          .widget<FadeTransition>(find.ancestor(of: what, matching: find.byType(FadeTransition)).first)
          .opacity
          .value;
      await openReview(tester, before: {1: three});
      await tapText(tester, 'Tekrara başla');
      expect(find.ancestor(of: find.text('The bus is late.'), matching: find.byType(Appearing)), findsNothing);
      await tester.tap(find.text('otobüs'));
      await tester.pump();
      final right = find.byWidgetPredicate((widget) => widget is ChoiceOption && widget.state == ChoiceState.correct);
      final changed = [find.text('Devam et'), find.text('otobüs, araç'), right];
      for (final what in changed) {
        expect(strength(what), lessThan(1), reason: '$what');
      }
      await tester.pump(Motion.quick);
      for (final what in changed) {
        expect(strength(what), 1, reason: '$what');
      }
      await tester.tap(find.text('Devam et'));
      await tester.pump();
      expect(strength(find.text('2 / 3')), 1, reason: 'the bar stays');
      expect(strength(find.byType(MarkedWord)), lessThan(1));
      await tester.pump(Motion.quick);
      expect(strength(find.byType(MarkedWord)), 1);
    });

    testWidgets('lets the two answers of a reader who judges themselves be seen coming', (tester) async {
      await openReview(tester, before: {1: three.sublist(0, 1)});
      await tapText(tester, 'Tekrara başla');
      await tester.tap(find.text('Anlamı göster'));
      await tester.pump();
      final known = find.text('Bildim');
      expect(find.ancestor(of: known, matching: find.byType(Appearing)), findsOneWidget);
      await tester.pumpAndSettle();
      await tester.tap(known);
      await tester.pumpAndSettle();
      expect(find.text('1 kelime tekrar ettin.'), findsOneWidget);
    });

    for (final (known, said) in [(true, 'Hepsini bildin.'), (false, 'Yarın yeniden sorulacaklar')]) {
      testWidgets('ends with "$said" when ${known ? 'all' : 'none'} were known', (tester) async {
        await openReview(tester, before: {1: three.sublist(0, 1)});
        await tapText(tester, 'Tekrara başla');
        await tapText(tester, 'Anlamı göster');
        await tapText(tester, known ? 'Bildim' : 'Bilemedim');
        expect(find.text('1 kelime tekrar ettin.'), findsOneWidget);
        expect(find.text(said), findsOneWidget);
      });
    }

    testWidgets('keeps the answers of a reader who leaves in between, without asking', (tester) async {
      final container = await openReview(tester, before: {1: three});
      await tapText(tester, 'Tekrara başla');
      await tapText(tester, 'otobüs');
      await tester.tap(find.byTooltip('Kapat'));
      await tester.pumpAndSettle();
      expect(find.byType(ReviewScreen), findsOneWidget);
      expect(find.text('2'), findsWidgets);
      final asked = [for (final word in container.read(reviewProvider).requireValue.today) word.lexeme];
      expect(asked, ['ticket|NOUN', 'way|NOUN']);
    });

    testWidgets('lets the reader judge when there are too few words of the kind to choose from', (tester) async {
      final container = await openReview(
        tester,
        before: {
          // Another kind of word, and one that means nearly the same, are no use.
          1: [three.first, look('get', here: 'almak', pos: 'VERB'), look('coach', here: 'otobüs')],
        },
      );
      await tapText(tester, 'Tekrara başla');
      expect(find.byType(ChoiceOption), findsNothing);
      expect(find.text('otobüs, araç'), findsNothing);
      await tapText(tester, 'Anlamı göster');
      expect(find.text('otobüs'), findsOneWidget);
      expect(find.text('otobüs, araç'), findsOneWidget);
      await tapText(tester, 'Bilemedim');
      expect(find.text('2 / 3'), findsOneWidget);
      final bus = (await words(container)).singleWhere((word) => word.lexeme == 'bus|NOUN');
      expect((bus.box, bus.wrongCount), (1, 1));
    });

    testWidgets('counts as time of the day', (tester) async {
      final container = await openReview(tester, before: {1: three});
      await tapText(tester, 'Tekrara başla');
      await tester.pump(const Duration(seconds: 10));
      await tapText(tester, 'otobüs');
      await tester.tap(find.byTooltip('Kapat'));
      await tester.pumpAndSettle();
      final database = container.read(databaseProvider);
      final today = LocalDay.of(clock.now());
      final day = await (database.select(
        database.dailyActivity,
      )..where((day) => day.localDay.equalsValue(today))).getSingle();
      expect(day.activeSeconds, greaterThanOrEqualTo(10));
      expect(day.reviewsDone, 1);
    });

    testWidgets('goes on when nothing can be written down', (tester) async {
      final disk = Disk();
      final container = await openReview(tester, before: {1: three}, disk: disk);
      disk.full = true;
      await tapText(tester, 'Tekrara başla');
      await tapText(tester, 'otobüs');
      await tapText(tester, 'Devam et');
      expect(find.text('2 / 3'), findsOneWidget);
      expect((await words(container)).map((word) => word.box), everyElement(1));
    });

    testWidgets('says so when the words cannot be read', (tester) async {
      final container = await openReview(
        tester,
        prepare: (container) => container.read(databaseProvider).customStatement('DROP TABLE lexeme_state'),
      );
      await expectLater(container.read(reviewSessionProvider.future), throwsA(anything));
    });

    testWidgets('that cannot be read says so, and its message leads back', (tester) async {
      final container = await openReview(
        tester,
        prepare: (container) => container.read(databaseProvider).customStatement('DROP TABLE lexeme_state'),
      );
      // The tab cannot lead there by now; a session that was open when the words got lost shows the same.
      unawaited(container.read(routerProvider).push(Paths.reviewSession));
      await tester.pumpAndSettle();
      final session = find.byType(ReviewSessionScreen);
      expect(find.descendant(of: session, matching: find.text('Kelimelerin açılamadı')), findsOneWidget);
      await tester.tap(find.descendant(of: session, matching: find.widgetWithText(AppButton, 'Geri')));
      await tester.pumpAndSettle();
      expect(session, findsNothing);
      expect(find.byType(ReviewScreen), findsOneWidget);
    });

    group('a button that is hit twice before the page has changed', () {
      /// Both taps reach the button that was on the screen: a slow phone draws the next card only after them.
      Future<void> hitTwice(WidgetTester tester, String label) async {
        final button = tester.widget<AppButton>(find.widgetWithText(AppButton, label));
        button.onPressed!();
        button.onPressed!();
        await tester.pumpAndSettle();
      }

      Future<int> answered(ProviderContainer container) async {
        final database = container.read(databaseProvider);
        final events = await database.select(database.events).get();
        return events.where((event) => event.type == EventType.reviewAnswered).length;
      }

      testWidgets('goes on by one card, not by two', (tester) async {
        final container = await openReview(tester, before: {1: three});
        await tapText(tester, 'Tekrara başla');
        await tapText(tester, 'otobüs');
        await hitTwice(tester, 'Devam et');
        expect(find.text('2 / 3'), findsOneWidget);
        expect(container.read(reviewSessionProvider).requireValue.shown, 1);
      });

      testWidgets('judges the card that was seen, and no other', (tester) async {
        final container = await openReview(
          tester,
          before: {
            1: [three.first, look('get', here: 'almak', pos: 'VERB'), look('coach', here: 'otobüs')],
          },
        );
        await tapText(tester, 'Tekrara başla');
        await tapText(tester, 'Anlamı göster');
        await hitTwice(tester, 'Bilemedim');
        expect(find.text('2 / 3'), findsOneWidget);
        expect(container.read(reviewSessionProvider).requireValue.answers, [false]);
        expect(await answered(container), 1);
      });

      testWidgets('ends the session at its last card, and does not leave it behind', (tester) async {
        final container = await openReview(tester, before: {1: three.sublist(0, 1)});
        await tapText(tester, 'Tekrara başla');
        await tapText(tester, 'Anlamı göster');
        await hitTwice(tester, 'Bildim');
        expect(tester.takeException(), isNull);
        expect(find.text('1 kelime tekrar ettin.'), findsOneWidget);
        expect(container.read(reviewSessionProvider).requireValue.isOver, isTrue);
        expect(await answered(container), 1);
      });

      testWidgets('shows the meaning of a card that has no options only', (tester) async {
        final container = await openReview(tester, before: {1: three});
        await tapText(tester, 'Tekrara başla');
        final notifier = container.read(reviewSessionProvider.notifier);
        // Nothing of this is on the screen of a card with options.
        notifier
          ..showMeaning()
          ..judge(known: true)
          ..goOn();
        await tester.pumpAndSettle();
        final session = container.read(reviewSessionProvider).requireValue;
        expect((session.shown, session.isShown), (0, false));
        expect(session.answers, isEmpty);
        expect(await answered(container), 0);
      });
    });
  });

  group('the story a word comes from', () {
    const sentence = 'The driver looks at the ticket.';

    /// A reader with one word of a story that is on the phone.
    Future<ProviderContainer> openWithStory(
      WidgetTester tester, {
      String said = sentence,
      FakeDevice? device,
      bool isOnPhone = true,
    }) {
      final content = FakeContent();
      content.publish(content.stories(1, layers: quizStory()));
      return openReview(
        tester,
        content: content,
        device: device,
        before: {
          1: [look('driver', here: 'şoför', index: 1, sentence: said)],
        },
        prepare: (container) async {
          await bring(tester, container);
          if (!isOnPhone) await container.read(storedStoriesProvider).removeAll();
        },
      );
    }

    testWidgets('gives wrong meanings and reads the sentence aloud', (tester) async {
      final device = FakeDevice();
      await openWithStory(tester, device: device);
      await tapText(tester, 'Tekrara başla');
      expect(find.byType(ChoiceOption), findsNWidgets(3));
      expect(find.widgetWithText(ChoiceOption, 'şoför'), findsOneWidget);
      expect(device.clipPlayers, isEmpty);
      await tester.tap(find.byTooltip('Cümleyi dinle'));
      await tester.pumpAndSettle();
      // The second sentence, from 3200 to 5000 milliseconds, with a little silence around it.
      expect(device.words.sounding?.from, const Duration(milliseconds: 3160));
      expect(device.words.speed, lessThan(1), reason: 'as slowly as the level is read');
      await tapText(tester, 'şoför');
      expect(device.words.sounding, isNull);
      await tapText(tester, 'Devam et');
      await tapText(tester, 'Bitir');
      expect(device.words.disposed, isTrue);
    });

    testWidgets('is not needed for the card', (tester) async {
      await openWithStory(tester, isOnPhone: false);
      await tapText(tester, 'Tekrara başla');
      expect(find.text('Anlamı göster'), findsOneWidget);
      expect(find.byTooltip('Cümleyi dinle'), findsNothing);
      expect(find.byType(MarkerStroke), findsOneWidget);
    });

    testWidgets('is not read aloud when it says something else by now', (tester) async {
      await openWithStory(tester, said: 'The driver looked at the ticket.');
      await tapText(tester, 'Tekrara başla');
      expect(find.byTooltip('Cümleyi dinle'), findsNothing);
      expect(find.byType(ChoiceOption), findsNWidgets(3));
    });

    testWidgets('says so when the phone does not let it be heard', (tester) async {
      final device = FakeDevice();
      await openWithStory(tester, device: device);
      await tapText(tester, 'Tekrara başla');
      await tester.tap(find.byTooltip('Cümleyi dinle'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Ses açılamadı'), findsNothing);
      device.words.refuses = true;
      await tester.tap(find.byTooltip('Cümleyi dinle'));
      await tester.pumpAndSettle();
      expect(find.text('Ses açılamadı. Cümleyi okuyup yanıtla.'), findsOneWidget);
    });

    testWidgets('says so when its sound cannot be opened', (tester) async {
      await openWithStory(tester, device: FakeDevice()..failToLoadClips = true);
      await tapText(tester, 'Tekrara başla');
      await tester.tap(find.byTooltip('Cümleyi dinle'));
      await tester.pumpAndSettle();
      expect(find.text('Ses açılamadı. Cümleyi okuyup yanıtla.'), findsOneWidget);
    });
  });

  group('good screens:', () {
    Future<ProviderContainer> openMixed(WidgetTester tester, Map<int, List<ProgressEvent>> before) =>
        openReview(tester, before: before, prepare: (container) async {});

    testOnPhones('the review without words, with words for tomorrow and with words for today', (tester) async {
      final container = await openMixed(tester, {});
      await expectGoodScreen(tester, container, 'review_empty');
      await container.read(eventLogProvider).append(look('rain'));
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'review_done');
      await ago(container, 1, three);
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'review_waiting');
    }, isWide: true);

    testOnPhones('the review session', (tester) async {
      final container = await openMixed(tester, {1: three});
      await tapText(tester, 'Tekrara başla');
      await expectGoodScreen(tester, container, 'review_card');
      await tapText(tester, 'yol');
      await expectGoodScreen(tester, container, 'review_card_wrong');
      for (final next in ['Devam et', 'bilet', 'Devam et', 'yol', 'Devam et']) {
        await tapText(tester, next);
      }
      await expectGoodScreen(tester, container, 'review_end');
    });

    testOnPhones('a card that the reader judges', (tester) async {
      final container = await openMixed(tester, {1: three.sublist(0, 1)});
      await tapText(tester, 'Tekrara başla');
      await expectGoodScreen(tester, container, 'review_judge');
      await tapText(tester, 'Anlamı göster');
      await expectGoodScreen(tester, container, 'review_judge_shown');
    });
  });

  testWidgets('a card with sound is a good screen as well', (tester) async {
    final content = FakeContent();
    content.publish(content.stories(1, layers: quizStory()));
    final container = await openReview(
      tester,
      content: content,
      before: {
        1: [look('driver', here: 'şoför', index: 1, sentence: 'The driver looks at the ticket.')],
      },
      prepare: (container) => bring(tester, container),
    );
    await tapText(tester, 'Tekrara başla');
    await expectGoodScreen(tester, container, 'review_card_sound');
  });

  test('options are mixed', () {
    // The place of the right one is found by its text, wherever chance has put it.
    final options = ['a', 'b', 'c']..shuffle(Random(3));
    final word = look('x', here: 'a').word!;
    expect(options[ReviewCard(word: word, options: options, sound: null).answer], 'a');
  });
}
