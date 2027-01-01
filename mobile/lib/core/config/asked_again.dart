import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/network/failures.dart';

/// How long an answer of the server is taken for what the server still says.
const answerHolds = Duration(hours: 1);

/// Something that is asked of the server when the app starts. Its value is why there was no answer, or null.
///
/// A phone keeps an app open for days, so one question for each start is not enough. It is asked again when the reader
/// comes back to the app and the answer is [answerHolds] old, or there was none the last time. Nothing is asked by
/// itself while the app stays in front.
mixin AskedAgain on AsyncNotifier<Failure?> {
  /// Null without an answer: none yet, or none the last time.
  DateTime? _answeredAt;

  /// Called first in [build].
  @protected
  void askAgainOnReturn() {
    final lifecycle = AppLifecycleListener(onResume: _comeBack);
    ref.onDispose(lifecycle.dispose);
    listenSelf((_, answer) {
      if (answer.isLoading) return;
      _answeredAt = answer.hasError || answer.value != null ? null : clock.now();
    });
  }

  void _comeBack() {
    if (_answeredAt case final answeredAt?) {
      final age = clock.now().difference(answeredAt);
      // An answer from a time to come says nothing: the clock of the phone was set back.
      if (!age.isNegative && age < answerHolds) return;
    }
    // The observer of the app writes down what goes wrong.
    again().ignore();
  }

  /// Asks again and ends when that is done. A question that is still under way is not asked a second time.
  Future<void> again() {
    if (!state.isLoading) ref.invalidateSelf();
    return future;
  }
}
