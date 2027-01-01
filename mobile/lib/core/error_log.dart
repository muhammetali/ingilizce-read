import 'dart:developer';

import 'package:flutter/foundation.dart';

/// Writes an error down. Nobody but the owner of the phone can read it.
///
/// The app from a shop writes it to the log of the phone: the one of the tools for developers is not built into it.
void logError(Object error, StackTrace? stack, {@visibleForTesting bool released = kReleaseMode}) => released
    ? debugPrint('litline: $error\n${stack ?? ''}')
    : log('error', name: 'litline', error: error, stackTrace: stack, level: 1000);

/// Ends when [work] does, and gives back whether it went well. When it fails, that is written down, and things go on
/// without it.
Future<bool> attempt(Future<void> work) async {
  try {
    await work;
    return true;
  } on Object catch (error, stack) {
    logError(error, stack);
    return false;
  }
}
