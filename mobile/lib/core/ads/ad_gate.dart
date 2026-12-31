import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The only places where the app may show an advertisement. Nobody outside features/ads knows more of ads than this,
/// and the screens for reading, questions and review do not even know this: `make ssot-check` sees to it.
abstract interface class AdGate {
  /// The questions about a story begin. What may be shown after them is fetched meanwhile.
  void quizOpened();

  /// The reader goes on from the result of a quiz. Completes when they can: at once, unless something is shown.
  Future<void> quizLeft();

  /// What belongs under a story of the library. [row] counts the stories of all units, from 1. Null where nothing is.
  Widget? underLibraryRow(int row, {required bool isLastOfUnit});

  /// Lets the reader change what they have allowed. Null where the law does not ask for it.
  Future<void> Function()? get changeChoices;
}

/// While there are no ads.
class NoAds implements AdGate {
  const NoAds();

  @override
  void quizOpened() {}

  @override
  Future<void> quizLeft() async {}

  @override
  Widget? underLibraryRow(int row, {required bool isLastOfUnit}) => null;

  @override
  Future<void> Function()? get changeChoices => null;
}

/// Set when the app starts. The preview has none.
final adGateProvider = Provider<AdGate>((ref) => const NoAds());
