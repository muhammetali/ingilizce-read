import 'dart:async';

import 'package:api_client/api_client.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:integration_test/integration_test.dart';
import 'package:litline/app/paths.dart';
import 'package:litline/app/router.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/config/remote_config.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/features/ads/application/ads.dart';
import 'package:litline/features/ads/data/google_ads.dart';
import 'package:litline/features/quiz/presentation/question_page.dart';
import 'package:litline/features/quiz/presentation/result_page.dart';

import '../test/support/app.dart';
import '../test/support/fake_content.dart';
import '../test/support/quiz_story.dart';
import 'support.dart';

/// Started by `make ads-test`: Google's sample ads in the real app, with made-up stories. Whenever a line begins with
/// LOOK, the script takes a picture of the phone, because nothing in here can see what the ad network draws.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  Future<void> look(WidgetTester tester, String name) async {
    debugPrint('LOOK $name');
    await tester.pump(const Duration(seconds: 6));
  }

  /// The app of a reader who has finished two stories, on a phone that stands in [place].
  Future<ProviderContainer> open(
    WidgetTester tester, {
    DebugGeography place = DebugGeography.debugGeographyOther,
  }) async {
    final content = FakeContent();
    content.publish(content.stories(8, layers: quizStory()));
    await ConsentInformation.instance.reset();
    final app = await openApp(tester, content, adNetwork: GoogleAds.of(Env.ofThisBuild(), pretendedPlace: place));
    await app.read(remoteConfigStoreProvider).save(const RemoteConfig(adsEnabled: true));
    for (var i = 0; i < 2; i++) {
      await app.read(eventLogProvider).append(const StoryCompleted('story-1', mode: ReadingMode.listen, seconds: 60));
    }
    for (var i = 0; i < 100 && app.read(consentProvider).value == null; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    return app;
  }

  /// Reads a story as far as the ads are concerned, answers its questions and goes on.
  Future<void> finishStory(WidgetTester tester, ProviderContainer app) async {
    await app.read(storyOpenerProvider).bring('story-1');
    unawaited(app.read(routerProvider).push(Paths.toQuiz('story-1')));
    app.read(adsProvider).quizOpened();
    await waitFor(tester, find.byType(QuestionPage));
    // Until it is there.
    await tester.pump(const Duration(seconds: 8));
    while (find.byType(QuestionPage).evaluate().isNotEmpty) {
      final quiz = tester.widget<QuestionPage>(find.byType(QuestionPage)).quiz;
      final choice = find.byType(ChoiceOption).at(quiz.item.answer);
      await tester.ensureVisible(choice);
      await tester.tap(choice);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Devam'));
      await tester.pumpAndSettle();
    }
    expect(find.byType(ResultPage), findsOneWidget);
    await tester.tap(find.text('Kütüphaneye dön'));
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('the card stands between the stories', (tester) async {
    final app = await open(tester);
    expect(app.read(consentProvider).requireValue.isOpen, isFalse, reason: 'nobody has to be asked here');
    // It comes before the reader does.
    await tester.pump(const Duration(seconds: 8));
    await tester.dragUntilVisible(
      find.byType(AdWidget),
      find.byType(Scrollable).first,
      const Offset(0, -120),
      maxIteration: 20,
    );
    await tester.pumpAndSettle();
    await look(tester, 'card');
  });

  testWidgets('the question is asked where it has to be', (tester) async {
    final app = await open(tester, place: DebugGeography.debugGeographyEea);
    debugPrint('CONSENT ${app.read(consentProvider)}');
    await finishStory(tester, app);
    await look(tester, 'question');
  });

  testWidgets('an ad for the whole screen follows the questions', (tester) async {
    await finishStory(tester, await open(tester));
    await look(tester, 'interstitial');
  });
}
