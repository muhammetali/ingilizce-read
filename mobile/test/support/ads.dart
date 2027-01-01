import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:litline/features/ads/application/ad_network.dart';

/// An ad network without a network. It has ads for everybody, at once, unless a test says otherwise.
class FakeAds implements AdNetwork {
  /// How often the app got it ready, and with that touched it at all.
  int starts = 0;
  final covers = <FakeCover>[];
  final questions = <FakeCover>[];
  final cards = <FakeCard>[];

  /// What holds where the phone is. As in most countries, nobody has to be asked.
  Consent allowed = (allowsAds: true, isOpen: false, canBeChanged: false);

  /// How often the app wanted to know it, and how often the reader has changed it.
  int consents = 0;
  int changes = 0;

  bool isEmpty = false;
  bool isBroken = false;

  /// While it is open, no ad arrives.
  Completer<void>? hold;

  @override
  Future<Consent> consent() async {
    consents++;
    return allowed;
  }

  @override
  Future<Cover?> loadQuestion() => _load(FakeCover.new, questions);

  /// While it is open, the reader has what they answered before them, to change it.
  Completer<void>? answering;

  @override
  Future<void> changeAnswer() async {
    changes++;
    await answering?.future;
  }

  @override
  Future<void> start() async {
    starts++;
    if (isBroken) throw StateError('the ad network is out of order');
  }

  @override
  Future<Cover?> loadInterstitial() => _load(FakeCover.new, covers);

  @override
  Future<AdCard?> loadCard(CardLook look) => _load(() => FakeCard(look), cards);

  Future<T?> _load<T>(T Function() make, List<T> made) async {
    await hold?.future;
    if (isEmpty) return null;
    made.add(make());
    return made.last;
  }
}

class FakeCover implements Cover {
  final _closed = Completer<void>();
  bool isShown = false;
  bool isDisposed = false;

  void close() => _closed.complete();

  @override
  Future<void> show() {
    isShown = true;
    return _closed.future;
  }

  @override
  void dispose() => isDisposed = true;
}

class FakeCard implements AdCard {
  FakeCard(this.look);

  final CardLook look;
  final key = GlobalKey();
  bool isDisposed = false;

  @override
  Widget build() => SizedBox.expand(key: key);

  @override
  void dispose() => isDisposed = true;
}
