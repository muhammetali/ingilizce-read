import 'dart:developer';

/// Writes an error down. Nobody but the owner of the phone can read it.
void logError(Object error, StackTrace? stack) =>
    log('error', name: 'litline', error: error, stackTrace: stack, level: 1000);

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
