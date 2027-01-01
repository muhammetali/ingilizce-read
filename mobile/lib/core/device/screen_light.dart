import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Tells the phone whether its screen may go dark by itself.
final screenLightProvider = Provider<Future<void> Function({required bool stayOn})>(
  (ref) =>
      ({required stayOn}) => WakelockPlus.toggle(enable: stayOn),
);

/// The screen stays lit for as long as anyone watches this, and follows the phone's own rule again when nobody does.
/// The reader watches it only while a story is read aloud.
final litScreenProvider = Provider.autoDispose<void>((ref) {
  final light = ref.watch(screenLightProvider);
  unawaited(light(stayOn: true));
  ref.onDispose(() => unawaited(light(stayOn: false)));
});
