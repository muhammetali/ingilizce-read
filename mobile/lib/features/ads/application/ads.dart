import 'dart:async';

import 'package:api_client/api_client.dart';
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/ads/ad_gate.dart';
import 'package:litline/core/config/remote_config.dart';
import 'package:litline/core/error_log.dart';
import 'package:litline/features/ads/application/ad_history.dart';
import 'package:litline/features/ads/application/ad_network.dart';
import 'package:litline/features/ads/application/ad_rules.dart';
import 'package:litline/features/ads/application/ad_stock.dart';
import 'package:litline/features/ads/presentation/ad_place.dart';

/// The gate while the rules allow ads.
class Ads implements AdGate {
  const Ads(this._providers, this._state, this._config, this._consent);

  /// How long an ad may cover the screen before the reader goes on without its word that it is over.
  static const longestAd = Duration(minutes: 2);

  /// The same for the question to the reader, who may take their time over it.
  static const longestQuestion = Duration(minutes: 10);

  /// Not the Ref of the gate: the gate is made anew whenever the rules change, and what it shows may outlast it.
  final ProviderContainer _providers;
  final AdState _state;
  final RemoteConfig _config;
  final Consent _consent;

  AdStock get _stock => _providers.read(adStockProvider);

  bool get _isDue => _consent.allowsAds && shouldShowInterstitial(_state, _config, clock.now());

  @override
  void quizOpened() {
    // Nothing is fetched that would not be shown.
    if (_consent.isOpen) {
      unawaited(_stock.fetchQuestion());
    } else if (_isDue) {
      unawaited(_stock.fetchInterstitial());
    }
  }

  /// One thing at a time: whoever has just been asked does not see an ad as well.
  @override
  Future<void> quizLeft() async {
    if (_consent.isOpen) {
      final question = _stock.takeQuestion();
      if (question == null) return;
      await _show(question, atMost: longestQuestion);
      _providers.invalidate(consentProvider);
    } else if (_isDue) {
      final ad = _stock.takeInterstitial();
      if (ad == null) return;
      // First: what cannot be written down would come back too soon.
      final history = _providers.read(adHistoryProvider);
      await _show(
        ad,
        atMost: longestAd,
        before: () => history.interstitialShown(finished: _state.finished),
      );
    }
  }

  /// Whatever goes wrong, the reader goes on, and after [atMost] without a word from what covers the screen as well.
  Future<void> _show(Cover cover, {required Duration atMost, Future<void> Function()? before}) async {
    try {
      await before?.call();
      await cover.show().timeout(atMost);
    } on Object catch (error, stack) {
      logError(error, stack);
    } finally {
      cover.dispose();
    }
  }

  @override
  Widget? underLibraryRow(int row, {required bool isLastOfUnit}) => switch (adPlaceUnder(row, _config)) {
    final place? when _consent.allowsAds => AdPlace(place, key: ValueKey((AdPlace, place)), isLastOfUnit: isLastOfUnit),
    _ => null,
  };

  @override
  Future<void> Function()? get changeChoices => _consent.canBeChanged ? _changeChoices : null;

  Future<void> _changeChoices() async {
    try {
      await _providers.read(adNetworkProvider).changeAnswer();
    } on Object catch (error, stack) {
      logError(error, stack);
    }
    _providers.invalidate(consentProvider);
  }
}

/// What the reader has allowed. Found out once for each start of the app, and after every answer.
final consentProvider = FutureProvider<Consent>((ref) => ref.watch(adNetworkProvider).consent(), retry: (_, _) => null);

/// The gate of the app. As long as there may be no ads, nothing of the network is touched.
final adsProvider = Provider<AdGate>((ref) {
  final config = ref.watch(remoteConfigProvider);
  if (!config.adsEnabled) return const NoAds();
  final state = ref.watch(adStateProvider).value;
  if (state == null || !mayShowAds(state, config)) return const NoAds();
  final consent = ref.watch(consentProvider).value;
  return consent == null ? const NoAds() : Ads(ref.container, state, config, consent);
});
