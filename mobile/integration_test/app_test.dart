import 'dart:async';
import 'dart:io';

import 'package:design_system/design_system.dart' show ChoiceOption, PlayButton, SelectBox, StoryRow;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:litline/app/app.dart';
import 'package:litline/app/paths.dart';
import 'package:litline/app/router.dart';
import 'package:litline/app/start.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/content/catalog_sync.dart';
import 'package:litline/core/content/content_files.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/database/database.dart' hide StoryRow;
import 'package:litline/core/database/tables.dart';
import 'package:litline/core/device/players.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/features/quiz/application/quiz.dart';
import 'package:litline/features/quiz/application/quiz_items.dart';
import 'package:litline/features/quiz/presentation/question_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader/reader.dart';

import '../test/support/device.dart';

/// Runs on a phone or simulator that does not have the app yet, against the local server (`make up`, `make
/// demo-content`): the app starts with its values, the welcome leads to the stories, the tabs work, its database opens,
/// the published stories are listed, one is read aloud by the real player, without a sound, and its quiz is answered.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('the app starts', (tester) async {
    late JustAudioClipPlayer words;
    final container = ProviderContainer(
      overrides: [
        envProvider.overrideWithValue(Env.ofThisBuild()),
        audioEngineProvider.overrideWithValue(() => JustAudioEngine(volume: 0)),
        clipPlayerProvider.overrideWithValue(() => words = JustAudioClipPlayer(volume: 0)),
      ],
    );
    addTearDown(container.dispose);
    final watch = Stopwatch()..start();
    await prepare(container);
    debugPrint('ready after ${watch.elapsedMilliseconds} ms');
    // An app without stories inside has to fetch the catalog first.
    expect(await container.read(catalogSyncProvider.future), isNull);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const LitlineApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Başla'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SelectBox).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Devam et'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Okumaya başla'));
    await tester.pumpAndSettle();
    for (final name in ['Tekrar', 'İlerleme', 'Kütüphane']) {
      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(name)));
      await tester.pumpAndSettle();
      expect(find.text(name), findsNWidgets(2));
    }
    expect(container.read(envProvider).course, 'en-tr');
    final database = container.read(databaseProvider);
    expect((await database.select(database.events).getSingle()).type, EventType.onboardingCompleted);
    final stories = await database.select(database.stories).get();
    expect(stories, isNotEmpty);
    expect(find.byType(StoryRow), findsNWidgets(stories.length));
    for (final story in stories) {
      final opened = await container.read(storyOpenerProvider).open(story.id);
      expect(opened.story.title, story.title);
      expect(File(opened.audio.path).existsSync() && File(opened.words.path).existsSync(), isTrue);
    }
    expect(await container.read(contentFilesProvider).names(), hasLength(6 * stories.length));

    await _read(tester, () => words);
    final finished = await database.select(database.storyProgress).get();
    expect(finished.where((story) => story.lastSentence != null), isNotEmpty);
    await waitFor(tester, find.text('Devam et'));

    unawaited(container.read(routerProvider).push(Paths.toQuiz(stories.first.id)));
    await _answer(tester, () => words);
    final answers = await database.select(database.events).get();
    expect(answers.where((event) => event.type == EventType.quizCompleted), hasLength(1));
  });
}

Future<void> waitFor(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(finder, findsWidgets);
}

/// Opens the first story and lets it be read, looks a word up, changes the voice and leaves.
Future<void> _read(WidgetTester tester, JustAudioClipPlayer Function() words) async {
  const moment = Duration(milliseconds: 600);
  await tester.tap(find.byType(StoryRow).first);
  await waitFor(tester, find.byType(ReaderView));
  final controller = readerOf(tester);
  for (var i = 0; i < 100 && controller.phase == ReaderPhase.loading; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(controller.phase, ReaderPhase.paused);

  // The marker moves word by word, stops after the sentence and goes on.
  await tester.tap(find.byTooltip('Oynat'));
  final seen = await _follow(tester, const Duration(seconds: 7));
  final places = [for (final ref in seen) ref.sentence * 100 + ref.token];
  expect(places, orderedEquals([...places]..sort()), reason: 'the marker went backwards: $seen');
  expect(seen.where((ref) => ref.sentence == 0).length, greaterThanOrEqualTo(4), reason: '$seen');
  expect(seen.any((ref) => ref.sentence >= 1), isTrue, reason: '$seen');

  // A word sounds from its own recording, twice in a row, and ends by itself.
  await tester.tap(find.byTooltip('Duraklat'));
  await tester.pump(moment);
  await tester.tapAt(wordAt(tester, 1, 1));
  await waitFor(tester, find.byType(WordBubble));
  final clip = controller.story!.sentences[1].tokens[1].clip;
  for (var time = 1; time <= 2; time++) {
    final playing = Stopwatch()..start();
    Duration? endedAfter;
    final ending = words().ended.listen((_) => endedAfter ??= playing.elapsed);
    await tester.tap(find.byTooltip('Kelimeyi dinle'));
    await tester.pump(const Duration(seconds: 3));
    await ending.cancel();
    debugPrint('word clip $time of ${clip.to - clip.from} ended after $endedAfter');
    expect(endedAfter, isNotNull, reason: 'time $time: the clip did not end by itself');
    expect(endedAfter, greaterThan((clip.to - clip.from) * 0.9), reason: 'time $time: the clip was cut short');
    expect(controller.phase, ReaderPhase.paused, reason: 'the story stays where it is');
  }

  // Another voice goes on with the same sentence.
  await tester.tap(find.byTooltip('Oynat'));
  await tester.pump(moment);
  final sentence = controller.currentSentence;
  final before = controller.story;
  await tester.tap(find.byTooltip('Okuma ayarları'));
  await waitFor(tester, find.text('Erkek'));
  await tester.pump(moment);
  await tester.tap(find.text('Erkek'));
  for (var i = 0; i < 100 && identical(controller.story, before); i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(controller.story, isNot(same(before)));
  expect(controller.currentSentence, greaterThanOrEqualTo(sentence));
  final more = await _follow(tester, const Duration(seconds: 3));
  expect(more.length, greaterThan(2), reason: 'the new voice does not move the marker');
  await tester.tapAt(const Offset(200, 80));
  await tester.pump(moment);
  await tester.tap(find.byTooltip('Kapat'));
  await tester.pumpAndSettle();
}

/// Answers every question of a quiz; the sentence to recognise is played by the real player.
Future<void> _answer(WidgetTester tester, JustAudioClipPlayer Function() player) async {
  await waitFor(tester, find.byType(QuestionPage));
  var heard = false;
  while (find.byType(QuestionPage).evaluate().isNotEmpty) {
    final Quiz(:item, :opened) = tester.widget<QuestionPage>(find.byType(QuestionPage)).quiz;
    if (item is ListeningQuestion) {
      heard = true;
      // Once by itself, which may already be under way, and once more on demand.
      final playing = Stopwatch()..start();
      Duration? endedAfter;
      final ending = player().ended.listen((_) => endedAfter ??= playing.elapsed);
      await tester.tap(find.byType(PlayButton));
      final length = (item.clip.to - item.clip.from) * (1 / ReadingSpeed.slow.rate);
      for (var i = 0; i < 100 && endedAfter == null; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await ending.cancel();
      debugPrint('sentence of ${item.clip.to - item.clip.from} in ${opened.row.levelCode} ended after $endedAfter');
      expect(endedAfter, isNotNull, reason: 'the sentence did not end by itself');
      expect(endedAfter, greaterThan((item.clip.to - item.clip.from) * 0.9), reason: 'the sentence was cut short');
      expect(endedAfter, lessThan(length * 1.5));
    }
    await tester.ensureVisible(find.byType(ChoiceOption).at(item.answer));
    await tester.tap(find.byType(ChoiceOption).at(item.answer));
    await waitFor(tester, find.text('Devam'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Devam'));
    await tester.pumpAndSettle();
  }
  expect(heard, isTrue, reason: 'no sentence to recognise');
  expect(find.text('Hepsi doğru.'), findsOneWidget);
  await tester.tap(find.text('Kütüphaneye dön'));
  await tester.pumpAndSettle();
}

/// The words that the marker visits while the story plays for [time].
Future<List<TokenRef>> _follow(WidgetTester tester, Duration time) async {
  final seen = <TokenRef>[];
  final watch = Stopwatch()..start();
  while (watch.elapsed < time) {
    await tester.pump(const Duration(milliseconds: 40));
    final token = readerOf(tester).activeToken.value;
    if (token != null && (seen.isEmpty || seen.last != token)) seen.add(token);
  }
  return seen;
}
