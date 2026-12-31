import 'package:api_client/api_client.dart';
import 'package:flutter/foundation.dart';

/// How many stories a reader finishes before they see the first ad.
const storiesWithoutAds = 2;

/// What decides whether there may be an ad.
@immutable
class AdState {
  const AdState({required this.isFirstSession, required this.finished, this.last});

  /// Whether the app runs for the first time since it was installed.
  final bool isFirstSession;

  /// How often a story was finished.
  final int finished;

  /// The last ad that filled the screen, with how often a story had been finished by then. Not counted by the time:
  /// the clock of the phone may have been wrong.
  final ({DateTime at, int finished})? last;

  @override
  bool operator ==(Object other) =>
      other is AdState && other.isFirstSession == isFirstSession && other.finished == finished && other.last == last;

  @override
  int get hashCode => Object.hash(isFirstSession, finished, last);
}

/// Nobody sees an ad while they get to know the app.
bool mayShowAds(AdState state, RemoteConfig config) =>
    config.adsEnabled && !state.isFirstSession && state.finished >= storiesWithoutAds;

/// Whether an ad may fill the screen now, between two stories.
bool shouldShowInterstitial(AdState state, RemoteConfig config, DateTime now) {
  if (!mayShowAds(state, config)) return false;
  final last = state.last;
  if (last == null) return true;
  // The clock may have been put back since.
  final passed = now.difference(last.at).abs();
  return passed >= Duration(seconds: config.interstitialMinIntervalS) &&
      state.finished - last.finished >= config.interstitialMinStories;
}

/// The place for an ad under a row of the library, both counted in the order of the list: rows from 1, places from 0.
int? adPlaceUnder(int row, RemoteConfig config) {
  final RemoteConfig(nativeAdFirstRow: first, nativeAdEveryRows: every) = config;
  if (first < 1 || row < first) return null;
  if (row == first) return 0;
  return every >= 1 && (row - first) % every == 0 ? (row - first) ~/ every : null;
}
