import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

/// Brings the errors of the providers there as well; Riverpod keeps them in the state of the provider.
final class ProviderErrors extends ProviderObserver {
  const ProviderErrors();

  @override
  void providerDidFail(ProviderObserverContext context, Object error, StackTrace stackTrace) => _log(error, stackTrace);
}

void _log(Object error, StackTrace? stack) =>
    log('uncaught error', name: 'litline', error: error, stackTrace: stack, level: 1000);
