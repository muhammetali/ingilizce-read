import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/app/paths.dart';
import 'package:litline/app/router.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/database/database.dart' hide StoryRow;
import 'package:litline/core/database/tables.dart' show EventType;
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/core/widgets/appearing.dart';
import 'package:litline/features/library/presentation/library_screen.dart';
import 'package:litline/features/quiz/application/quiz.dart';
import 'package:litline/features/quiz/application/quiz_items.dart';
import 'package:litline/features/quiz/presentation/question_page.dart';
import 'package:litline/features/quiz/presentation/quiz_screen.dart';
import 'package:litline/features/quiz/presentation/result_page.dart';
import 'package:reader/reader.dart';

import 'support/app.dart';
import 'support/device.dart';
import 'support/fake_content.dart';
import 'support/phone.dart';
import 'support/quiz_story.dart';
import 'support/screens.dart';

void main() {
  late FakeContent content;
  late FakeDevice device;
  late List<Object?> haptics;
  setUp(() {
    content = FakeContent();
    device = FakeDevice();
    haptics = [];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
  });

  /// Opens the app and over the library the quiz of story [number] out of two.
  Future<ProviderContainer> openQuiz(
    WidgetTester tester, {
    int number = 1,
    List<ProgressEvent> before = const [],
    bool fetched = true,
    Disk? disk,
  }) async {
    content.publish(content.stories(2, layers: quizStory()));
    final container = await openApp(tester, content, device: device, disk: disk);
    for (final event in before) {
      await container.read(eventLogProvider).append(event);
    }
    if (fetched) {
      final brought = container.read(storyOpenerProvider).bring('story-$number');
      await tester.pumpAndSettle();
      await brought;
    }
    unawaited(container.read(routerProvider).push(Paths.toQuiz('story-$number')));
    await tester.pumpAndSettle();
    return container;
  }

  Quiz quizOf(WidgetTester tester) => tester.widget<QuestionPage>(find.byType(QuestionPage)).quiz;

  Future<void> choose(WidgetTester tester, {required bool right}) async {
    final item = quizOf(tester).item;
    final option = right ? item.answer : (item.answer + 1) % item.options.length;
    final choice = find.byType(ChoiceOption).at(option);
    await tester.ensureVisible(choice);
    await tester.tap(choice);
    await tester.pumpAndSettle();
  }

  Future<void> goOn(WidgetTester tester) async {
    await tester.tap(find.text('Devam et'));
    await tester.pumpAndSettle();
  }

  /// Answers everything that is still open; the questions in [wrong] are counted from the first one.
  Future<void> answerAll(WidgetTester tester, {Set<int> wrong = const {}}) async {
    while (find.byType(QuestionPage).evaluate().isNotEmpty) {
      final quiz = quizOf(tester);
      if (quiz.answer == null) await choose(tester, right: !wrong.contains(quiz.shown));
      await goOn(tester);
    }
  }

  /// Answers everything right, the last question on a phone without room, and goes on to the result.
  Future<(ProviderContainer, Disk)> answerOnFullPhone(WidgetTester tester) async {
    final disk = Disk();
    final container = await openQuiz(tester, disk: disk);
    for (var i = 0; i < 5; i++) {
      await choose(tester, right: true);
      await goOn(tester);
    }
    disk.full = true;
    await choose(tester, right: true);
    await tester.tap(find.text('Devam et'));
    await pumpAFewTimes(tester);
    return (container, disk);
  }

  Future<List<Json>> written(ProviderContainer container, EventType type) async {
    final database = container.read(databaseProvider);
    return [
      for (final event in await database.select(database.events).get())
        if (event.type == type) event.payload,
    ];
  }

  List<ChoiceState> states(WidgetTester tester) => [
    for (final option in tester.widgetList<ChoiceOption>(find.byType(ChoiceOption))) option.state,
  ];

  group('a question about the story', () {
    testWidgets('is asked with its translation at the first level', (tester) async {
      await openQuiz(tester);
      expect(find.text('What does Deniz buy?'), findsOneWidget);
      expect(find.text('Deniz ne alır?'), findsOneWidget);
      expect(find.text('1 / 6'), findsOneWidget);
      expect(find.text('Devam et'), findsNothing);
      expect(states(tester), everyElement(ChoiceState.open));
    });

    testWidgets('is asked without it when the translations are not always shown', (tester) async {
      final container = await openQuiz(tester);
      await container.read(preferencesStoreProvider).choose(Choice.translation, TranslationMode.onTap);
      await tester.pumpAndSettle();
      expect(find.text('Deniz ne alır?'), findsNothing);
    });

    testWidgets('says what was wrong and why, and waits for the reader', (tester) async {
      await openQuiz(tester);
      await choose(tester, right: false);
      final answer = quizOf(tester).item.answer;
      expect(states(tester)[answer], ChoiceState.correct);
      expect(states(tester)[(answer + 1) % 3], ChoiceState.wrong);
      expect(states(tester)[(answer + 2) % 3], ChoiceState.other);
      expect(find.text('Deniz buys a ticket.'), findsOneWidget);
      expect(find.text('Bilet alır.'), findsOneWidget);
      expect(haptics, ['HapticFeedbackType.errorNotification']);
      await tester.pump(const Duration(minutes: 1));
      expect(find.text('1 / 6'), findsOneWidget);
      await goOn(tester);
      expect(find.text('2 / 6'), findsOneWidget);
      expect(find.text('Who looks at the ticket?'), findsOneWidget);
    });

    testWidgets('cannot be answered twice', (tester) async {
      await openQuiz(tester);
      await choose(tester, right: true);
      expect(haptics, ['HapticFeedbackType.successNotification']);
      final before = states(tester);
      expect(before.where((state) => state == ChoiceState.other), hasLength(2));
      await choose(tester, right: false);
      expect(states(tester), before);
      expect(haptics, hasLength(1));
    });

    testWidgets('tells a screen reader whether the answer was right', (tester) async {
      final semantics = tester.ensureSemantics();
      await openQuiz(tester);
      await choose(tester, right: false);
      expect(find.bySemanticsLabel(RegExp(r'^Yanlış\nDeniz buys a ticket\.')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^Doğru\nA ticket$')), findsOneWidget);
      semantics.dispose();
    });
  });

  group('what an answer changes does not cut in:', () {
    /// How much of [what] is to be seen: it is drawn through the fade next above it.
    double strength(WidgetTester tester, Finder what) => tester
        .widget<FadeTransition>(find.ancestor(of: what, matching: find.byType(FadeTransition)).first)
        .opacity
        .value;

    final rightOption = find.byWidgetPredicate(
      (widget) => widget is ChoiceOption && widget.state == ChoiceState.correct,
    );

    /// Gives the right answer and draws one picture.
    Future<void> answer(WidgetTester tester) async {
      await tester.tap(find.byType(ChoiceOption).at(quizOf(tester).item.answer));
      await tester.pump();
    }

    testWidgets('the button, the note and the colours of the options fade in', (tester) async {
      await openQuiz(tester);
      await answer(tester);
      final changed = [find.text('Devam et'), find.text('Bilet alır.'), rightOption];
      for (final what in changed) {
        expect(strength(tester, what), lessThan(1), reason: '$what');
      }
      await tester.pump(Motion.quick);
      for (final what in changed) {
        expect(strength(tester, what), 1, reason: '$what');
      }
      // The look from before the answer is taken away with the next picture.
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.byType(ChoiceOption), findsNWidgets(3));
    });

    testWidgets('the next question fades in, the first one comes with its page', (tester) async {
      await openQuiz(tester);
      expect(find.ancestor(of: find.text('What does Deniz buy?'), matching: find.byType(Appearing)), findsNothing);
      await choose(tester, right: true);
      await tester.tap(find.text('Devam et'));
      await tester.pump();
      final next = find.text('Who looks at the ticket?');
      expect(strength(tester, next), lessThan(1));
      await tester.pump(Motion.quick);
      expect(strength(tester, next), 1);
    });

    testWidgets('nothing fades for those who do not want movement', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await openQuiz(tester);
      await answer(tester);
      for (final what in [find.text('Devam et'), find.text('Bilet alır.'), rightOption]) {
        expect(strength(tester, what), 1, reason: '$what');
      }
      expect(find.byType(ChoiceOption), findsNWidgets(3));
      await tester.tap(find.text('Devam et'));
      await tester.pump();
      expect(strength(tester, find.text('Who looks at the ticket?')), 1);
    });
  });

  testWidgets('a word is asked in its sentence, where it is marked', (tester) async {
    final semantics = tester.ensureSemantics();
    await openQuiz(tester);
    for (var i = 0; i < 3; i++) {
      await choose(tester, right: true);
      await goOn(tester);
    }
    expect(find.text('Bu cümlede işaretli kelimenin anlamı ne?'), findsOneWidget);
    final sentence = tester.widget<MarkerStroke>(find.byType(MarkerStroke));
    expect(sentence.range!.textInside(sentence.text), 'ticket');
    final said = tester.getSemantics(find.bySemanticsLabel('Deniz buys a ticket. İşaretli kelime: ticket'));
    expect(partsInOtherLanguages(said.attributedLabel), [('en', 'Deniz buys a ticket.'), ('en', 'ticket')]);
    expect([for (final option in quizOf(tester).item.options) option], unorderedEquals(['bilet', 'çanta', 'yol']));
    await choose(tester, right: false);
    expect(find.text('Deniz bir bilet alır.'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a sentence is heard once by itself, at the speed of the reader, and again on demand', (tester) async {
    final container = await openQuiz(tester);
    for (var i = 0; i < 5; i++) {
      expect(device.words.sounding, isNull);
      await choose(tester, right: true);
      await goOn(tester);
    }
    expect(find.text('Hangi cümleyi duydun?'), findsOneWidget);
    final question = quizOf(tester).item as ListeningQuestion;
    expect(device.words.loaded!.path, startsWith('audio-en-us-1'));
    expect(device.words.speed, container.read(preferencesProvider).speedFor('A1').rate);
    expect(device.words.sounding, question.clip);
    // The button says that it plays, and stops it.
    expect(tester.widget<PlayButton>(find.byType(PlayButton)).playing, isTrue);
    await tester.tap(find.byTooltip('Durdur'));
    await tester.pumpAndSettle();
    expect(device.words.sounding, isNull);
    await tester.tap(find.byTooltip('Cümleyi dinle'));
    await tester.pumpAndSettle();
    device.words.end();
    await tester.pumpAndSettle();
    expect(tester.widget<PlayButton>(find.byType(PlayButton)).playing, isFalse);
    await tester.tap(find.byTooltip('Cümleyi dinle'));
    expect(device.words.sounding, question.clip);
    await choose(tester, right: true);
    expect(device.words.sounding, isNull);
    expect(find.text(question.sentence.translation!), findsOneWidget);
  });

  testWidgets('a sentence that the phone does not let be heard: the reader is told, and can answer', (tester) async {
    await openQuiz(tester);
    device.words.refuses = true;
    for (var i = 0; i < 5; i++) {
      await choose(tester, right: true);
      await goOn(tester);
    }
    expect(find.text('Ses şu an çalınamıyor. Birazdan yeniden dinle.'), findsOneWidget);
    expect(tester.widget<PlayButton>(find.byType(PlayButton)).playing, isFalse);
    device.words.refuses = false;
    await tester.tap(find.byTooltip('Cümleyi dinle'));
    expect(device.words.sounding, isNotNull);
  });

  testWidgets('a story whose sound cannot be opened is asked about without listening', (tester) async {
    device.failToLoadClips = true;
    await openQuiz(tester);
    expect(find.text('1 / 5'), findsOneWidget);
    expect(quizOf(tester).items.whereType<ListeningQuestion>(), isEmpty);
  });

  group('the answers', () {
    testWidgets('are written down when all are given', (tester) async {
      final container = await openQuiz(tester);
      for (var i = 0; i < 5; i++) {
        await choose(tester, right: i != 0 && i != 3);
        await goOn(tester);
      }
      expect(await written(container, EventType.quizAnswered), isEmpty);
      await choose(tester, right: true);
      final answers = await written(container, EventType.quizAnswered);
      expect([for (final answer in answers) answer['correct']], [false, true, true, false, true, true]);
      expect(
        [for (final answer in answers) answer['item_kind']],
        ['question', 'question', 'question', 'word', 'word', 'listening'],
      );
      expect(await written(container, EventType.quizCompleted), [
        {'correct': 4, 'total': 6},
      ]);
      final database = container.read(databaseProvider);
      final story = await database.select(database.storyProgress).getSingle();
      expect(story.bestQuizRatio, closeTo(4 / 6, 0.001));
    });

    testWidgets('a word that was wrong comes into the first box of the review, a right one does not', (tester) async {
      final container = await openQuiz(tester);
      await answerAll(tester, wrong: {3});
      final database = container.read(databaseProvider);
      final word = await database.select(database.lexemeState).getSingle();
      expect((word.lexeme, word.box, word.wrongCount), ('ticket|NOUN', 1, 1));
    });

    testWidgets('are lost when the reader leaves, who is asked before', (tester) async {
      final container = await openQuiz(tester);
      await choose(tester, right: true);
      await tester.tap(find.byTooltip('Kapat'));
      await tester.pumpAndSettle();
      expect(find.text('Testten çıkılsın mı?'), findsOneWidget);
      expect(find.text('Yanıtların kaydedilmez.'), findsOneWidget);
      await tester.tap(find.text('Teste dön'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 6'), findsOneWidget);

      // The button of the phone asks as well.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Çık'));
      await tester.pumpAndSettle();
      expect(find.byType(QuizScreen), findsNothing);
      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(await written(container, EventType.quizAnswered), isEmpty);
      expect(await written(container, EventType.quizCompleted), isEmpty);
      expect(device.words.disposed, isTrue);
    });

    testWidgets('nobody is asked who has not answered yet, or has answered everything', (tester) async {
      final container = await openQuiz(tester);
      await tester.tap(find.byTooltip('Kapat'));
      await tester.pumpAndSettle();
      expect(find.byType(QuizScreen), findsNothing);

      unawaited(container.read(routerProvider).push(Paths.toQuiz('story-1')));
      await tester.pumpAndSettle();
      for (var i = 0; i < 5; i++) {
        await choose(tester, right: true);
        await goOn(tester);
      }
      await choose(tester, right: true);
      await tester.tap(find.byTooltip('Kapat'));
      await tester.pumpAndSettle();
      expect(find.byType(QuizScreen), findsNothing);
      expect(await written(container, EventType.quizCompleted), hasLength(1));
    });

    group('that a full phone cannot write down', () {
      testWidgets('are not passed off as saved: the result says so and offers to try again', (tester) async {
        final (container, _) = await answerOnFullPhone(tester);
        expect(find.text('Hepsi doğru.'), findsOneWidget);
        expect(find.text('Yanıtların kaydedilmedi.'), findsOneWidget);
        expect(find.text('Kaydedilemedi. Yeniden dene.'), findsOneWidget);
        expect(find.widgetWithText(AppButton, 'Yeniden dene'), findsOneWidget);
        expect(find.text('Sıradaki hikâye'), findsNothing);
        expect(find.text('Kütüphaneye dön'), findsNothing);
        expect(await written(container, EventType.quizAnswered), isEmpty);
        expect(await written(container, EventType.quizCompleted), isEmpty);
      });

      testWidgets('are written when the reader tries again and there is room', (tester) async {
        final (container, disk) = await answerOnFullPhone(tester);
        // The first word about it has left the screen.
        await tester.pumpAndSettle(const Duration(seconds: 5));
        expect(find.text('Kaydedilemedi. Yeniden dene.'), findsNothing);
        expect(find.text('Yanıtların kaydedilmedi.'), findsOneWidget);
        await tester.tap(find.widgetWithText(AppButton, 'Yeniden dene'));
        await pumpAFewTimes(tester);
        expect(await written(container, EventType.quizCompleted), isEmpty);
        expect(find.text('Kaydedilemedi. Yeniden dene.'), findsOneWidget);
        expect(find.widgetWithText(AppButton, 'Yeniden dene'), findsOneWidget);

        disk.full = false;
        await tester.tap(find.widgetWithText(AppButton, 'Yeniden dene'));
        await tester.pumpAndSettle(const Duration(seconds: 5));
        expect(await written(container, EventType.quizAnswered), hasLength(6));
        expect(await written(container, EventType.quizCompleted), [
          {'correct': 6, 'total': 6},
        ]);
        expect(find.widgetWithText(AppButton, 'Yeniden dene'), findsNothing);
        expect(find.text('Yanıtların kaydedilmedi.'), findsNothing);
        expect(find.text('Sıradaki hikâye'), findsOneWidget);
      });

      testWidgets('can still be lost, so the reader is asked before leaving', (tester) async {
        final (container, _) = await answerOnFullPhone(tester);
        await tester.tap(find.byTooltip('Kapat'));
        await pumpAFewTimes(tester);
        expect(find.text('Testten çıkılsın mı?'), findsOneWidget);
        await tester.tap(find.text('Teste dön'));
        await pumpAFewTimes(tester);
        expect(find.byType(ResultPage), findsOneWidget);

        await tester.binding.handlePopRoute();
        await pumpAFewTimes(tester);
        await tester.tap(find.text('Çık'));
        await tester.pumpAndSettle(const Duration(seconds: 5));
        expect(find.byType(QuizScreen), findsNothing);
        expect(await written(container, EventType.quizCompleted), isEmpty);
      });
    });
  });

  group('the result', () {
    testWidgets('shows the number, what was wrong with its explanation, and the new words', (tester) async {
      await openQuiz(tester);
      await answerAll(tester, wrong: {1, 4});
      expect(find.byType(ResultPage), findsOneWidget);
      expect(find.text('4 / 6'), findsOneWidget);
      expect(find.text('Yanlış yaptığın'), findsOneWidget);
      expect(find.byType(Disclosure), findsNWidgets(2));
      expect(find.text('Şoför bakar.'), findsNothing);
      await tester.tap(find.text('Who looks at the ticket?'));
      await tester.pumpAndSettle();
      expect(find.text('The driver'), findsOneWidget);
      expect(find.text('The driver looks at the ticket.'), findsOneWidget);
      expect(find.text('Şoför bakar.'), findsOneWidget);
      expect(find.text('Tekrar listene eklendi'), findsOneWidget);
      expect(find.text('driver'), findsNWidgets(2), reason: 'the missed question and the list');
      final line = tester.widget<ProgressLine>(find.byType(ProgressLine)).value;
      expect(line, allOf(greaterThan(0), lessThan(1)), reason: 'as much of it as was right');
    });

    testWidgets('says only that when everything was right', (tester) async {
      await openQuiz(tester);
      await answerAll(tester);
      expect(find.text('Hepsi doğru.'), findsOneWidget);
      expect(tester.widget<ProgressLine>(find.byType(ProgressLine)).value, 1);
      expect(find.text('6 / 6'), findsNothing);
      expect(find.text('Yanlış yaptığın'), findsNothing);
      expect(find.text('Tekrar listene eklendi'), findsNothing);
    });

    testWidgets('names the words that were looked up in the story as well', (tester) async {
      await openQuiz(
        tester,
        before: const [
          WordTapped(
            'story-1',
            sentence: 5,
            token: 3,
            word: MetWord(
              lexeme: 'way|NOUN',
              sentence: 5,
              token: 3,
              sentenceText: 'Nobody knows the way.',
              tokenStart: 17,
              tokenEnd: 20,
              contextGloss: 'yol',
              lexemeGloss: 'yol',
            ),
          ),
        ],
      );
      await answerAll(tester, wrong: {3});
      expect(find.text('way, ticket'), findsOneWidget);
    });

    testWidgets('leads to the next story, and from there back to the library', (tester) async {
      await openQuiz(tester);
      await answerAll(tester);
      await tester.tap(find.text('Sıradaki hikâye'));
      await tester.pumpAndSettle();
      expect(find.byType(QuizScreen), findsNothing);
      expect(find.byType(ReaderView), findsOneWidget);
      expect(content.asked.where((path) => path.contains('stories/story-2/')), isNotEmpty);
      await tester.tap(find.byTooltip('Kapat'));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryScreen), findsOneWidget);
    });

    testWidgets('leads to the library after the last story of the level', (tester) async {
      await openQuiz(tester, number: 2);
      await answerAll(tester);
      expect(find.text('Sıradaki hikâye'), findsNothing);
      await tester.tap(find.text('Kütüphaneye dön'));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryScreen), findsOneWidget);
    });
  });

  group('the advice about the level', () {
    /// Reads three stories of A1 without looking anything up, and ends the quiz about the third.
    Future<ProviderContainer> finishThree(WidgetTester tester, {Disk? disk}) async {
      content.publish(content.levels({'A1': 4, 'A2': 2}));
      final container = await openApp(tester, content, device: device, disk: disk);
      for (final story in ['A2-1', 'A1-1', 'A1-2', 'A1-3']) {
        await container.read(eventLogProvider).append(StoryCompleted(story, mode: ReadingMode.listen, seconds: 60));
      }
      final brought = container.read(storyOpenerProvider).bring('A1-3');
      await tester.pumpAndSettle();
      await brought;
      unawaited(container.read(routerProvider).push(Paths.toQuiz('A1-3')));
      await tester.pumpAndSettle();
      await answerAll(tester);
      return container;
    }

    const question = 'Bu seviye sana kolay geliyor olabilir. A2 seviyesini denemek ister misin?';

    testWidgets('when it is taken, the next story is the first unread one of the other level', (tester) async {
      final container = await finishThree(tester);
      expect(find.text(question), findsOneWidget);
      await tester.tap(find.text('A2 seviyesine geç'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Seviyen artık A2.'), findsOneWidget);
      await pumpAFewTimes(tester);
      expect(find.text(question), findsNothing);
      expect(await written(container, EventType.levelChanged), [
        {'from': 'A1', 'to': 'A2', 'reason': 'suggested'},
      ]);
      await tester.tap(find.text('Sıradaki hikâye'));
      await tester.pumpAndSettle();
      expect(content.asked.where((path) => path.contains('stories/A2-2/')), isNotEmpty);
      expect(content.asked.where((path) => path.contains('stories/A1-4/')), isEmpty);
    });

    testWidgets('when it is not wanted, nothing changes and it is gone', (tester) async {
      final container = await finishThree(tester);
      await tester.tap(find.text('Burada kal'));
      await tester.pumpAndSettle();
      expect(find.text(question), findsNothing);
      expect(await written(container, EventType.levelChanged), isEmpty);
      expect(await written(container, EventType.levelKept), [
        {'level': 'A1', 'offered': 'A2'},
      ]);
      await tester.tap(find.text('Sıradaki hikâye'));
      await tester.pumpAndSettle();
      expect(content.asked.where((path) => path.contains('stories/A1-4/')), isNotEmpty);
    });

    testWidgets('stays when the answer cannot be written down', (tester) async {
      final disk = Disk();
      final container = await finishThree(tester, disk: disk);
      disk.full = true;
      await tester.tap(find.text('A2 seviyesine geç'));
      await pumpAFewTimes(tester);
      expect(find.text(question), findsOneWidget);
      expect(find.text('Seviyen artık A2.'), findsNothing);
      expect(await written(container, EventType.levelChanged), isEmpty);
    });

    testOnPhones('is a good screen', (tester) async {
      final container = await finishThree(tester);
      await expectGoodScreen(tester, container, 'quiz_result_advice');
    });
  });

  testWidgets('the time counts for the quiz of the story', (tester) async {
    final container = await openQuiz(tester);
    await tester.pump(const Duration(seconds: 10));
    await tester.tap(find.byTooltip('Kapat'));
    await tester.pumpAndSettle();
    final times = await written(container, EventType.activeTime);
    expect([for (final time in times) time['screen']], contains('quiz'));
  });

  testWidgets('a story that cannot be fetched can be tried again', (tester) async {
    content.publish(content.stories(1, layers: quizStory()));
    final container = await openApp(tester, content, device: device);
    content.broken = DioExceptionType.connectionError;
    unawaited(container.read(routerProvider).push(Paths.toQuiz('story-1')));
    await tester.pumpAndSettle();
    expect(find.text('Hikâye açılamadı'), findsOneWidget);
    content.broken = null;
    await tester.tap(find.text('Yeniden dene'));
    await tester.pumpAndSettle();
    expect(find.text('What does Deniz buy?'), findsOneWidget);
  });

  group('good screens:', () {
    testOnPhones('the three kinds of question and the result', (tester) async {
      content.publish(content.stories(2, layers: quizStory()));
      final container = await openQuiz(tester);
      await expectGoodScreen(tester, container, 'quiz_story');
      await choose(tester, right: false);
      await expectGoodScreen(tester, container, 'quiz_story_wrong');
      await goOn(tester);
      for (var i = 0; i < 2; i++) {
        await choose(tester, right: true);
        await goOn(tester);
      }
      await expectGoodScreen(tester, container, 'quiz_word');
      await choose(tester, right: false);
      await expectGoodScreen(tester, container, 'quiz_word_wrong');
      await goOn(tester);
      await choose(tester, right: true);
      await goOn(tester);
      await expectGoodScreen(tester, container, 'quiz_listening');
      await choose(tester, right: true);
      // What is cut off at the edge of the page is too small to hit, and nobody would.
      await tester.ensureVisible(find.byType(PlayButton));
      await expectGoodScreen(tester, container, 'quiz_listening_right');
      await goOn(tester);
      await tester.tap(find.byType(Disclosure).first);
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'quiz_result');
    });

    testOnPhones('leaving', (tester) async {
      final container = await openQuiz(tester);
      await choose(tester, right: true);
      await tester.tap(find.byTooltip('Kapat'));
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'quiz_leave');
    });

    testOnPhones('nothing wrong', (tester) async {
      final container = await openQuiz(tester);
      await answerAll(tester);
      await expectGoodScreen(tester, container, 'quiz_result_right');
    });

    testOnPhones('answers that are not written down', (tester) async {
      final (container, disk) = await answerOnFullPhone(tester);
      // The paper is a choice that is written down as well.
      disk.full = false;
      await expectGoodScreen(tester, container, 'quiz_result_unwritten');
      expect(find.widgetWithText(AppButton, 'Yeniden dene'), findsOneWidget);
    });
  });
}
