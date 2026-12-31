import 'package:api_client/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/features/ads/application/ad_rules.dart';

void main() {
  final now = DateTime(2027, 1, 5, 20);
  const on = RemoteConfig(
    adsEnabled: true,
    interstitialMinIntervalS: 600,
    interstitialMinStories: 2,
    nativeAdFirstRow: 6,
    nativeAdEveryRows: 12,
  );
  AdState state({
    bool isFirstSession = false,
    int finished = 10,
    int? since,
    Duration ago = const Duration(hours: 1),
  }) => AdState(
    isFirstSession: isFirstSession,
    finished: finished,
    last: since == null ? null : (at: now.subtract(ago), finished: finished - since),
  );

  test('the settings start without ads', () => expect(const RemoteConfig().adsEnabled, isFalse));

  group('whether there may be ads at all', () {
    test('when nothing speaks against it', () => expect(mayShowAds(state(), on), isTrue));
    test('not while they are switched off', () => expect(mayShowAds(state(), const RemoteConfig()), isFalse));
    test('not in the first session', () => expect(mayShowAds(state(isFirstSession: true), on), isFalse));
    test('not before two stories are finished', () {
      expect(
        [
          for (final finished in [0, 1, 2, 3]) mayShowAds(state(finished: finished), on),
        ],
        [false, false, true, true],
      );
    });
  });

  group('whether an ad may fill the screen', () {
    test('when there was none before', () => expect(shouldShowInterstitial(state(), on, now), isTrue));
    test('not where there may be no ads', () {
      expect(shouldShowInterstitial(state(), const RemoteConfig(), now), isFalse);
      expect(shouldShowInterstitial(state(isFirstSession: true), on, now), isFalse);
      expect(shouldShowInterstitial(state(finished: 1), on, now), isFalse);
    });
    test('not before enough time has passed', () {
      bool after(int seconds) => shouldShowInterstitial(state(since: 5, ago: Duration(seconds: seconds)), on, now);
      expect([after(0), after(599), after(600)], [false, false, true]);
    });
    test('not before enough stories are finished', () {
      expect(
        [
          for (final since in [0, 1, 2]) shouldShowInterstitial(state(since: since), on, now),
        ],
        [false, false, true],
      );
    });
    test('also when the clock of the phone was put back since', () {
      final ahead = state(since: 2, ago: const Duration(days: -400));
      expect(shouldShowInterstitial(ahead, on, now), isTrue);
    });
  });

  Map<int, int> places(RemoteConfig config) => {for (var row = 1; row <= 40; row++) row: ?adPlaceUnder(row, config)};

  // Ads are to stay few: whoever raises these numbers does it against this wish.
  group('with the settings the app comes with, once ads are switched on', () {
    const settings = RemoteConfig(adsEnabled: true);

    /// After which of ten stories, read one after the other, an ad fills the screen.
    List<int> adsWhenAStoryTakes(Duration time) {
      final ads = <int>[];
      ({DateTime at, int finished})? last;
      for (var story = 1; story <= 10; story++) {
        final at = now.add(time * story);
        final state = AdState(isFirstSession: false, finished: 10 + story, last: last);
        if (!shouldShowInterstitial(state, settings, at)) continue;
        ads.add(story);
        last = (at: at, finished: state.finished);
      }
      return ads;
    }

    test('a quick reader sees one in twenty minutes', () {
      expect(adsWhenAStoryTakes(const Duration(minutes: 4)), [1, 6]);
    });
    test('a slow reader sees one in three stories', () {
      expect(adsWhenAStoryTakes(const Duration(minutes: 15)), [1, 4, 7, 10]);
    });
    test('the thirty stories of the library have two cards between them', () {
      expect(places(settings).keys.where((row) => row <= 30), [8, 28]);
    });
  });

  group('the places in the library', () {
    test('are under the first row that is set, and then at equal distances', () {
      expect(places(on), {6: 0, 18: 1, 30: 2});
    });
    test('make no sense with some settings, and then there are none', () {
      expect(places(const RemoteConfig(nativeAdFirstRow: 0, nativeAdEveryRows: 1)), isEmpty);
      expect(places(const RemoteConfig(nativeAdFirstRow: -3, nativeAdEveryRows: 3)), isEmpty);
      expect(places(const RemoteConfig(nativeAdFirstRow: 6, nativeAdEveryRows: 0)), {6: 0});
    });
  });
}
