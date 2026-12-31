import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/error_log.dart';
import 'package:litline/features/ads/application/ad_network.dart';
import 'package:litline/features/ads/data/google_ads.dart';

/// The ads that have arrived and wait to be seen. It lasts as long as the app runs.
class AdStock {
  AdStock(this._network);

  /// The network does not pay for an ad that is seen more than an hour after it came.
  static const freshFor = Duration(minutes: 55);

  final AdNetwork _network;

  late final _interstitial = _Shelf(() => _ask(_network.loadInterstitial));
  late final _question = _Shelf(() => _ask(_network.loadQuestion, isAd: false));
  final _cards = <int, ({AdCard card, CardLook look, DateTime since})>{};
  final _fetching = <int, (CardLook, Future<AdCard?>)>{};

  /// Fetches the ad that fills the screen, unless one is there or on its way.
  Future<void> fetchInterstitial() => _interstitial.fill();

  /// Gives it away: it can be shown once. Null when none is there.
  Cover? takeInterstitial() => _interstitial.take();

  /// The same for the question whether there may be ads.
  Future<void> fetchQuestion() => _question.fill();

  Cover? takeQuestion() => _question.take();

  /// The ad for a place in the library, if it is there already.
  AdCard? cardAt(int place, CardLook look) => switch (_cards[place]) {
    (:final card, look: final had, :final since) when had == look && _isFresh(since) => card,
    _ => null,
  };

  /// The same, fetched if it has to be. Null when the network has none.
  Future<AdCard?> fetchCard(int place, CardLook look) async {
    if (cardAt(place, look) case final card?) return card;
    if (_fetching[place] case (final asked, final coming) when asked == look) return coming;
    final coming = _fetchCard(place, look);
    _fetching[place] = (look, coming);
    try {
      return await coming;
    } finally {
      if (_fetching[place]?.$2 == coming) _fetching.remove(place);
    }
  }

  Future<AdCard?> _fetchCard(int place, CardLook look) async {
    final card = await _ask(() => _network.loadCard(look));
    if (card == null) return null;
    _cards[place]?.card.dispose();
    _cards[place] = (card: card, look: look, since: clock.now());
    return card;
  }

  /// Nothing that goes wrong with an ad is worth a word to the reader.
  Future<T?> _ask<T>(Future<T?> Function() load, {bool isAd = true}) async {
    try {
      if (isAd) await _network.start();
      return await load();
    } on Object catch (error, stack) {
      logError(error, stack);
      return null;
    }
  }

  void dispose() {
    _interstitial.take()?.dispose();
    _question.take()?.dispose();
    for (final (:card, look: _, since: _) in _cards.values) {
      card.dispose();
    }
  }
}

bool _isFresh(DateTime since) => clock.now().difference(since).abs() < AdStock.freshFor;

/// Room for one thing that covers the screen.
class _Shelf {
  _Shelf(this._load);

  final Future<Cover?> Function() _load;
  ({Cover cover, DateTime since})? _kept;
  bool _isLoading = false;

  Future<void> fill() async {
    final kept = _kept;
    if (_isLoading || kept != null && _isFresh(kept.since)) return;
    _isLoading = true;
    final cover = await _load();
    _isLoading = false;
    if (cover == null) return;
    _kept?.cover.dispose();
    _kept = (cover: cover, since: clock.now());
  }

  /// What is too old stays, until the next one takes its place.
  Cover? take() {
    final kept = _kept;
    if (kept == null || !_isFresh(kept.since)) return null;
    _kept = null;
    return kept.cover;
  }
}

final adNetworkProvider = Provider<AdNetwork>((ref) => GoogleAds.of(ref.watch(envProvider)));

final adStockProvider = Provider<AdStock>((ref) {
  final stock = AdStock(ref.watch(adNetworkProvider));
  ref.onDispose(stock.dispose);
  return stock;
});
