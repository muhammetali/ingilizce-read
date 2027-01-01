import 'dart:async';

import 'package:clock/clock.dart';
import 'package:design_system/design_system.dart' show ChoiceOption, PaperTheme, StoryRow;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:litline/app/app.dart';
import 'package:litline/app/paths.dart';
import 'package:litline/app/router.dart';
import 'package:litline/app/start.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/content/catalog_sync.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/database/database.dart' hide StoryRow;
import 'package:litline/core/device/players.dart';
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/met_word.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/features/quiz/presentation/question_page.dart';
import 'package:litline/features/review/application/review_session.dart';
import 'package:reader/reader.dart';

import '../test/support/device.dart';
import 'support.dart';

/// Started by `make store-screens`: the app as the pages in the shops show it, with the published stories and a reader
/// who has been at it for a week. Whenever a line begins with LOOK, the script takes a picture of the phone.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  const read = ['The Wrong Bus', 'Music at Night', 'The Cat at the Door', 'Lunch for Two'];
  const shown = 'The Red Umbrella';

  Future<void> look(WidgetTester tester, String name) async {
    debugPrint('LOOK $name');
    // A picture of a busy computer can take a while, and nothing in here notices when it is there.
    await tester.pump(const Duration(seconds: 9));
  }

  testWidgets('the screens for the shops', (tester) async {
    final app = containerFrom(
      (overrides) => ProviderContainer(
        overrides: [
          envProvider.overrideWithValue(Env.ofThisBuild()),
          audioEngineProvider.overrideWithValue(() => JustAudioEngine(volume: 0)),
          clipPlayerProvider.overrideWithValue(() => JustAudioClipPlayer(volume: 0)),
          ...overrides,
        ],
      ),
    );
    addTearDown(app.dispose);
    await prepare(app);
    expect(await app.read(catalogSyncProvider.future), isNull);
    final database = app.read(databaseProvider);
    final ids = {for (final story in await database.select(database.stories).get()) story.title: story.id};
    await _aWeek(app, [for (final title in read) ids[title]!]);
    final wishes = app.read(preferencesStoreProvider);
    await wishes.choose(Choice.theme, PaperTheme.white);

    await tester.pumpWidget(UncontrolledProviderScope(container: app, child: const AppRoot()));
    await waitFor(tester, find.byType(StoryRow));
    await tester.pumpAndSettle();
    await look(tester, 'library');

    final router = app.read(routerProvider);
    Future<void> visit(String path, Finder sign) async {
      unawaited(router.push(path));
      await waitFor(tester, sign);
      await tester.pumpAndSettle();
    }

    Future<void> leave() async {
      router.pop();
      await tester.pumpAndSettle();
    }

    await visit(Paths.toReader(ids[shown]!), find.byType(ReaderView));
    await _playUntil(tester, const TokenRef(3, 3));
    await look(tester, 'reader');
    await tester.tapAt(wordAt(tester, 6, 1));
    await waitFor(tester, find.byType(WordBubble));
    await look(tester, 'bubble');
    await leave();
    await visit(Paths.toReader(ids[shown]!), find.byType(ReaderView));
    await tester.tap(find.byTooltip('Okuma ayarları'));
    await tester.pumpAndSettle();
    await look(tester, 'settings');
    await tester.tapAt(const Offset(40, 80));
    await tester.pumpAndSettle();
    await leave();

    await visit(Paths.toQuiz(ids[shown]!), find.byType(QuestionPage));
    final quiz = tester.widget<QuestionPage>(find.byType(QuestionPage)).quiz;
    await tester.tap(find.byType(ChoiceOption).at(quiz.item.answer));
    await tester.pumpAndSettle();
    await look(tester, 'quiz');
    await leave();

    await visit(Paths.reviewSession, find.byTooltip('Cümleyi dinle'));
    final card = app.read(reviewSessionProvider).requireValue.card;
    await tester.tap(find.byType(ChoiceOption).at(card.answer));
    await tester.pumpAndSettle();
    await look(tester, 'review');
    await leave();

    // No page of a shop shows this one: it is here so that all three tabs are seen on a tablet, lying and upright.
    router.go(Paths.review);
    await tester.pumpAndSettle();
    await look(tester, 'words');

    router.go(Paths.progress);
    await tester.pumpAndSettle();
    await look(tester, 'progress');

    await wishes.choose(Choice.theme, PaperTheme.night);
    await visit(Paths.toReader(ids[shown]!), find.byType(ReaderView));
    await _playUntil(tester, const TokenRef(5, 1));
    await look(tester, 'night');
  });
}

/// Six days on which the goal was reached, with a story and its new words every other day.
Future<void> _aWeek(ProviderContainer app, List<String> stories) async {
  final log = app.read(eventLogProvider);
  Future<void> daysAgo(int days, List<ProgressEvent> events) =>
      withClock(Clock.fixed(DateTime.now().subtract(Duration(days: days))), () => log.appendAll(events));

  await daysAgo(6, const [OnboardingCompleted(level: 'A1', dailyGoalMinutes: 10)]);
  for (var day = 6; day > 0; day--) {
    await daysAgo(day, const [ActiveTime(seconds: 660, screen: ActiveScreen.reader)]);
  }
  for (final (i, id) in stories.indexed) {
    final opened = await app.read(storyOpenerProvider).open(id);
    final words = <MetWord>{};
    for (final sentence in opened.story.sentences) {
      for (final token in sentence.tokens) {
        final word = token.pos == 'NOUN' ? metWord(opened, TokenRef(sentence.index, token.index)) : null;
        if (word != null && words.every((other) => other.lexeme != word.lexeme)) words.add(word);
      }
    }
    await daysAgo(6 - i, [
      StoryCompleted(id, mode: ReadingMode.listen, seconds: 120),
      for (final word in words.take(5)) WordTapped(id, sentence: word.sentence, token: word.token, word: word),
      QuizCompleted(id, correct: 7, total: 8),
    ]);
  }
  await daysAgo(0, const [ActiveTime(seconds: 420, screen: ActiveScreen.reader)]);
}

/// Lets the story be read until the marker is on [place], and stops it there.
Future<void> _playUntil(WidgetTester tester, TokenRef place) async {
  final controller = readerOf(tester);
  for (var i = 0; i < 100 && controller.phase == ReaderPhase.loading; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.tap(find.byTooltip('Oynat'));
  for (var i = 0; i < 4000 && controller.activeToken.value != place; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  await controller.pause();
  await tester.pumpAndSettle();
  expect(controller.activeToken.value, place);
}
