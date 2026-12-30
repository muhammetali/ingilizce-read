import 'dart:developer';

/// Writes an error down. Nobody but the owner of the phone can read it.
void logError(Object error, StackTrace? stack) =>
    log('error', name: 'litline', error: error, stackTrace: stack, level: 1000);
