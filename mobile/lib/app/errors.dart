import 'dart:developer';

import 'package:flutter/foundation.dart';

/// The one place where errors end that nobody handled. They stay on the phone.
void logUncaughtErrors() {
  final show = FlutterError.onError;
  FlutterError.onError = (details) {
    show?.call(details);
    _log(details.exception, details.stack);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    _log(error, stack);
    // Not handled: a debug build still prints it.
    return false;
  };
}

void _log(Object error, StackTrace? stack) =>
    log('uncaught error', name: 'litline', error: error, stackTrace: stack, level: 1000);
