import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override, ProviderListenable;
import 'package:litline/core/ads/ad_gate.dart';
import 'package:litline/core/config/app_version.dart';
import 'package:litline/core/config/remote_config.dart';
import 'package:litline/core/content/seed_installer.dart';
import 'package:litline/core/content/stored_stories.dart';
import 'package:litline/core/error_log.dart';
import 'package:litline/core/progress/reader_profile.dart';
import 'package:litline/core/reminders/reminders.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/features/ads/application/ad_history.dart';
import 'package:litline/features/ads/application/ads.dart';
import 'package:litline/features/preview/application/preview.dart';

typedef NewContainer = ProviderContainer Function(List<Override> overrides);

/// What the app works with, made by [create]. The preview makes the same once more for itself.
ProviderContainer containerFrom(NewContainer create) => create([
  startApartProvider.overrideWithValue((changes) async {
    final apart = create(changes);
    await prepare(apart);
    return apart;
  }),
  // Not in the preview.
  adGateProvider.overrideWith((ref) => ref.watch(adsProvider)),
]);

/// Reads from the phone what the first picture depends on, so that it is right at once. Nothing here waits for the
/// network, and nothing that goes wrong here keeps the app closed: the screens say what is missing.
Future<void> prepare(ProviderContainer container) async {
  await Future.wait([
    _ready(container, savedPreferencesProvider),
    _ready(container, savedRemoteConfigProvider),
    _ready(container, savedReaderProfileProvider),
    // Whether this version may be used at all depends on it.
    _ready(container, appVersionProvider),
  ]);
  try {
    await container.read(storedStoriesProvider).reconcile();
    await container.read(seedProvider.future);
  } on Object catch (error, stack) {
    logError(error, stack);
  }
}

/// What is asked of the server when the first picture is there.
void askServer(ProviderContainer container) => unawaited(container.read(remoteConfigSyncProvider.future));

/// The daily reminder is kept up to date for as long as the app runs. Only here: whoever looks at the preview has other
/// settings there, and is reminded by the app itself.
void keepReminding(ProviderContainer container) => container.listen(remindersProvider, (_, _) {});

/// Watches for as long as the app runs whether there may be ads. Called when the app starts, because a reader who is new
/// then sees none until they open it the next time.
void watchForAds(ProviderContainer container) => container
  ..read(isFirstSessionProvider)
  ..listen(adGateProvider, (_, _) {});

/// Listened to for as long as the app runs: without a listener the value would not be kept up to date.
Future<void> _ready<T>(ProviderContainer container, ProviderListenable<AsyncValue<T>> provider) {
  final done = Completer<void>();
  void complete() {
    if (!done.isCompleted) done.complete();
  }

  container.listen(
    provider,
    fireImmediately: true,
    // The observer of the app writes the error down.
    onError: (_, _) => complete(),
    (_, value) {
      if (!value.isLoading) complete();
    },
  );
  return done.future;
}
