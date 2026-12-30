import 'package:design_system/design_system.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/error_log.dart';
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/l10n/generated/app_localizations.dart';

/// Writes down what the reader chose on a screen. Says so there when that is not possible, and gives back whether it
/// was.
Future<bool> writeDown(BuildContext context, WidgetRef ref, ProgressEvent event) async {
  try {
    await ref.read(eventLogProvider).append(event);
    return true;
  } on Exception catch (error, stack) {
    logError(error, stack);
    if (context.mounted) showAppToast(context, AppLocalizations.of(context).save_failed);
    return false;
  }
}
