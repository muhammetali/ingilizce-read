import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/error_log.dart';
import 'package:litline/core/settings/preferences.dart';

/// MainActivity answers here. The name and the three words are written there once more.
const _phone = MethodChannel('litline/launch_paper');

/// The phone draws the first picture of a start itself, before the app runs, light or dark. For as long as anyone
/// watches this, it hears how bright the paper is that the reader has chosen, so that the next start begins like it.
///
/// Only Android listens, and from 12 on it keeps the answer (UiModeManager.setApplicationNightMode). The first picture
/// has two colours, a light and a dark one: a reader on straw paper starts on white. An older Android and the iPhone
/// cannot be told; their first picture follows the setting of the phone.
final launchPaperProvider = Provider<void>((ref) {
  if (defaultTargetPlatform != TargetPlatform.android) return;
  final nightMode = ref.watch(
    // Before the choices are read there is nothing to tell: "like the phone" would take back what the phone keeps.
    savedPreferencesProvider.select((saved) => saved.hasValue ? _nightModeOf(saved.requireValue.theme) : null),
  );
  if (nightMode != null) unawaited(attempt(_phone.invokeMethod<void>('setNightMode', nightMode)));
});

String _nightModeOf(PaperTheme? paper) => switch (paper) {
  null => 'auto',
  final chosen => AppColors.forPaper(chosen).brightness == Brightness.dark ? 'yes' : 'no',
};
