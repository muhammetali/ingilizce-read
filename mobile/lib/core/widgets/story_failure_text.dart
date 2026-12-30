import 'package:litline/core/network/failures.dart';
import 'package:litline/l10n/generated/app_localizations.dart';

/// Why a story cannot be brought to the phone, and what the reader can do about it.
String storyFailureText(AppLocalizations texts, Failure failure) => switch (failure) {
  OfflineFailure() => texts.story_failed_offline,
  StorageFailure() => texts.story_failed_full,
  UnsupportedSchemaFailure() => texts.catalog_update_app,
  TimeoutFailure() || ServerFailure() || IntegrityFailure() || CancelledFailure() => texts.story_failed,
};
