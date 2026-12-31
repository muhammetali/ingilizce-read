import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/features/ads/application/ad_network.dart';

/// Google AdMob.
class GoogleAds implements AdNetwork {
  /// With [pretendedPlace] a simulator asks as if it stood there, to see the question for the reader.
  GoogleAds.of(Env env, {DebugGeography? pretendedPlace})
    : _units = defaultTargetPlatform == TargetPlatform.iOS ? env.iosAds : env.androidAds,
      _consentQuestion = ConsentRequestParameters(
        consentDebugSettings: pretendedPlace == null ? null : ConsentDebugSettings(debugGeography: pretendedPlace),
      );

  /// The name under which AdCardFactory is registered on both platforms.
  static const _cardFactory = 'ad_card';

  /// Nobody is followed: what a reader did before plays no part in what they see.
  static const _request = AdRequest(nonPersonalizedAds: true);

  final AdUnits _units;
  final ConsentRequestParameters _consentQuestion;

  @override
  Future<Consent> consent() async {
    final information = ConsentInformation.instance;
    final asked = Completer<void>();
    information.requestConsentInfoUpdate(_consentQuestion, asked.complete, (error) {
      // What was known the last time still holds.
      debugPrint('Whether the reader has to be asked is not known anew: ${error.message}');
      asked.complete();
    });
    await asked.future;
    final (allowsAds, status, choices) = await (
      information.canRequestAds(),
      information.getConsentStatus(),
      information.getPrivacyOptionsRequirementStatus(),
    ).wait;
    return (
      allowsAds: allowsAds,
      isOpen: status == ConsentStatus.required,
      canBeChanged: choices == PrivacyOptionsRequirementStatus.required,
    );
  }

  @override
  Future<Cover?> loadQuestion() {
    final loaded = Completer<Cover?>();
    ConsentForm.loadConsentForm((form) => loaded.complete(_Question(form)), (error) {
      debugPrint('The reader cannot be asked: ${error.message}');
      loaded.complete(null);
    });
    return loaded.future;
  }

  @override
  Future<void> changeAnswer() => ConsentForm.showPrivacyOptionsForm((error) {
    if (error != null) debugPrint('The answer cannot be changed: ${error.message}');
  });

  late final Future<void> _started = _start();

  @override
  Future<void> start() => _started;

  Future<void> _start() async {
    // The app is for readers from 13 on and does not know who is how old: everybody gets what suits the youngest.
    await MobileAds.instance.updateRequestConfiguration(
      RequestConfiguration(
        maxAdContentRating: MaxAdContentRating.g,
        ageRestrictedTreatment: AgeRestrictedTreatment.teen,
      ),
    );
    await MobileAds.instance.initialize();
  }

  @override
  Future<Cover?> loadInterstitial() {
    final loaded = Completer<Cover?>();
    unawaited(
      InterstitialAd.load(
        adUnitId: _units.interstitial,
        request: _request,
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) => loaded.complete(_Interstitial(ad)),
          onAdFailedToLoad: (error) {
            debugPrint('No ad for the whole screen: $error');
            loaded.complete(null);
          },
        ),
      ).catchError(loaded.completeError),
    );
    return loaded.future;
  }

  @override
  Future<AdCard?> loadCard(CardLook look) {
    final loaded = Completer<AdCard?>();
    final ad = NativeAd(
      adUnitId: _units.card,
      factoryId: _cardFactory,
      request: _request,
      customOptions: look.options,
      listener: NativeAdListener(
        onAdLoaded: (ad) => loaded.complete(_Card(ad as NativeAd)),
        onAdFailedToLoad: (ad, error) {
          debugPrint('No ad for the library: $error');
          unawaited(ad.dispose());
          loaded.complete(null);
        },
      ),
    );
    unawaited(ad.load().catchError(loaded.completeError));
    return loaded.future;
  }
}

class _Question implements Cover {
  _Question(this._form);

  final ConsentForm _form;

  @override
  Future<void> show() {
    final answered = Completer<void>();
    _form.show((error) {
      if (error != null) debugPrint('The reader could not be asked: ${error.message}');
      answered.complete();
    });
    return answered.future;
  }

  @override
  void dispose() => unawaited(_form.dispose());
}

class _Interstitial implements Cover {
  _Interstitial(this._ad);

  final InterstitialAd _ad;

  @override
  Future<void> show() async {
    final closed = Completer<void>();
    _ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (_) => closed.complete(),
      onAdFailedToShowFullScreenContent: (_, error) {
        debugPrint('The ad for the whole screen could not be shown: $error');
        closed.complete();
      },
    );
    await _ad.show();
    await closed.future;
  }

  @override
  void dispose() => unawaited(_ad.dispose());
}

class _Card implements AdCard {
  _Card(this._ad);

  final NativeAd _ad;

  /// The view can be on the screen only once. With this it moves when its place in the list is made anew.
  final _key = GlobalKey();

  @override
  Widget build() => AdWidget(key: _key, ad: _ad);

  @override
  void dispose() => unawaited(_ad.dispose());
}
