import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Something that covers the whole screen for a while.
abstract interface class Cover {
  /// Completes when the reader is back in the app, or at once when it cannot be shown.
  Future<void> show();

  void dispose();
}

/// An ad in a list. It can be in one place of the screen at a time.
abstract interface class AdCard {
  Widget build();

  void dispose();
}

/// How an ad in a list looks, in the measures of Flutter. The network draws it with the means of the phone.
@immutable
class CardLook {
  const CardLook(this.options);

  /// What the views in AdCardFactory.kt and AdCardFactory.swift read.
  final Map<String, Object> options;

  @override
  bool operator ==(Object other) => other is CardLook && mapEquals(other.options, options);

  @override
  int get hashCode => Object.hashAllUnordered(options.entries.map((entry) => Object.hash(entry.key, entry.value)));
}

/// What the reader has allowed. In some countries they have to be asked before the first ad.
typedef Consent = ({
  /// Whether an ad may be asked for.
  bool allowsAds,

  /// Whether the reader has yet to be asked.
  bool isOpen,

  /// Whether they must be able to change their mind.
  bool canBeChanged,
});

/// Where the ads come from.
abstract interface class AdNetwork {
  /// Finds out what holds where the phone is. Without a connection it is what was known the last time.
  Future<Consent> consent();

  /// The question to the reader. Null when there is none.
  Future<Cover?> loadQuestion();

  /// Opens what the reader has answered, to be changed. Completes when they are done.
  Future<void> changeAnswer();

  /// Gets the network ready, once. No ad is asked of it before.
  Future<void> start();

  /// Null when there is none.
  Future<Cover?> loadInterstitial();

  /// Null when there is none.
  Future<AdCard?> loadCard(CardLook look);
}
