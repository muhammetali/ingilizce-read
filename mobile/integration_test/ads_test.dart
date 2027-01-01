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
import 'package:litline/features/ads/application/ad_network.dart';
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

  late WatchedNetwork network;

  Future<void> look(WidgetTester tester, String name) async {
    debugPrint('LOOK $name');
    await tester.pump(const Duration(seconds: 6));
  }

  /// A simulator on a busy computer can take long to get its first ad.
  Future<void> until(WidgetTester tester, bool Function() isThere) async {
    for (var i = 0; i < 600 && !isThere(); i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(isThere(), isTrue, reason: 'nothing came from the ad network');
  }

  /// The app of a reader who has finished two stories, on a phone that stands in [place].
  Future<ProviderContainer> open(
    WidgetTester tester, {
    DebugGeography place = DebugGeography.debugGeographyOther,
  }) async {
    final content = FakeContent();
    // More than a large tablet shows at once: an ad only takes a place that the reader has yet to come to.
    content.publish(content.stories(30, layers: quizStory()));
    await ConsentInformation.instance.reset();
    network = WatchedNetwork(GoogleAds.of(Env.ofThisBuild(), pretendedPlace: place));
    final app = await openApp(tester, content, adNetwork: network);
    await app.read(remoteConfigStoreProvider).save(const RemoteConfig(adsEnabled: true));
    for (var i = 0; i < 2; i++) {
      await app.read(eventLogProvider).append(const StoryCompleted('story-1', mode: ReadingMode.listen, seconds: 60));
    }
    await until(tester, () => app.read(consentProvider).value != null);
    return app;
  }

  /// Reads a story as far as the ads are concerned, answers its questions and goes on.
  Future<void> finishStory(WidgetTester tester, ProviderContainer app) async {
    await app.read(storyOpenerProvider).bring('story-1');
    unawaited(app.read(routerProvider).push(Paths.toQuiz('story-1')));
    app.read(adsProvider).quizOpened();
    await waitFor(tester, find.byType(QuestionPage));
    await until(tester, () => network.covers > 0);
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
    await tester.tap(find.text('Kütüphaneye dön'));
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(ResultPage), findsOneWidget, reason: 'the app waits behind what covers it');
  }

  testWidgets('the card stands between the stories', (tester) async {
    final app = await open(tester);
    expect(app.read(consentProvider).requireValue.isOpen, isFalse, reason: 'nobody has to be asked here');
    // It comes before the reader does.
    await until(tester, () => find.byType(AdWidget, skipOffstage: false).evaluate().isNotEmpty);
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
    expect(app.read(consentProvider).requireValue.isOpen, isTrue);
    await finishStory(tester, app);
    await look(tester, 'question');
  });

  testWidgets('an ad for the whole screen follows the questions', (tester) async {
    await finishStory(tester, await open(tester));
    await look(tester, 'interstitial');
  });
}

/// Says when something that covers the whole screen has come.
class WatchedNetwork implements AdNetwork {
  WatchedNetwork(this._network);

  final AdNetwork _network;
  int covers = 0;

  Future<Cover?> _count(Future<Cover?> loaded) async {
    final cover = await loaded;
    if (cover != null) covers++;
    return cover;
  }

  @override
  Future<Cover?> loadInterstitial() => _count(_network.loadInterstitial());

  @override
  Future<Cover?> loadQuestion() => _count(_network.loadQuestion());

  @override
  Future<AdCard?> loadCard(CardLook look) => _network.loadCard(look);

  @override
  Future<Consent> consent() => _network.consent();

  @override
  Future<void> changeAnswer() => _network.changeAnswer();

  @override
  Future<void> start() => _network.start();
}
