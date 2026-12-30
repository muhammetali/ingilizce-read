import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:litline/core/config/env.dart';
import 'package:litline/core/content/catalog_source.dart';
import 'package:litline/core/content/catalog_store.dart';
import 'package:litline/core/content/catalog_sync.dart';
import 'package:litline/core/content/content_files.dart';
import 'package:litline/core/content/seed_installer.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/error_log.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/network/server.dart';
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/progress/reader_profile.dart';
import 'package:litline/features/preview/application/preview_content.dart';
import 'package:litline/features/preview/application/preview_token.dart';
import 'package:path_provider/path_provider.dart';

/// Makes everything that the app works with once more, with [changes], ready for the first picture.
typedef StartApart = Future<ProviderContainer> Function(List<Override> changes);

/// Set when the app starts.
final startApartProvider = Provider<StartApart>(
  (ref) => throw UnimplementedError('startApartProvider is set when the app starts'),
);

/// How to leave the preview. Null in the app itself.
final leavePreviewProvider = Provider<VoidCallback?>((ref) => null);

/// Where the sounds lie while the preview is open. The system may empty it at any time.
final previewFilesProvider = Provider<ContentFiles>(
  (ref) => FolderFiles(() async => Directory('${(await getTemporaryDirectory()).path}/preview')),
);

/// Shows the staff the stories that readers do not see yet. The preview is the whole app once more, with a database in
/// memory and a folder of its own: whatever is done there, the progress and the stories of this phone are out of reach.
/// Its value is that second app while it is open. The widget that shows it lets go of it.
class Preview extends Notifier<ProviderContainer?> {
  @override
  ProviderContainer? build() => null;

  /// Makes it ready for [show]. Throws a [Failure]; one of the server with the status 401 when it does not know
  /// [token]. The phone remembers a token that was good.
  Future<ProviderContainer> load(String token) async {
    final app = ref.read(startApartProvider);
    final tokens = ref.read(previewTokenProvider);
    final profile = ref.read(readerProfileProvider);
    final database = await _databaseLikeOurs();
    final preview = await app(_changes(token, database));
    try {
      if (profile.level case final level?) {
        final event = OnboardingCompleted(level: level, dailyGoalMinutes: profile.dailyGoalMinutes);
        await preview.read(eventLogProvider).append(event);
      }
      if (await preview.read(catalogSyncProvider.future) case final failure?) throw failure;
    } on Object {
      preview.dispose();
      rethrow;
    }
    try {
      await tokens.write(token);
    } on StorageFailure catch (failure, stack) {
      // It has to be typed again the next time.
      logError(failure, stack);
    }
    return preview;
  }

  void show(ProviderContainer preview) => state = preview;

  void leave() => state = null;

  /// Looks and sounds as the reader has set it. What is changed in the preview is gone with it.
  Future<AppDatabase> _databaseLikeOurs() async {
    // They have nothing in common, not even a file.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final ours = ref.read(databaseProvider);
    final settings = await ours.select(ours.settings).get();
    final config = await ours.select(ours.remoteConfigState).get();
    final database = AppDatabase.inMemory();
    await database.batch(
      (batch) => batch
        ..insertAll(database.settings, settings)
        ..insertAll(database.remoteConfigState, config),
    );
    return database;
  }

  List<Override> _changes(String token, AppDatabase database) {
    final server = Provider<Server>(
      (ref) => Server(ref.watch(dioProvider), ref.watch(envProvider).apiBase, token: token),
    );
    return [
      databaseProvider.overrideWith((ref) {
        ref.onDispose(database.close);
        return database;
      }),
      contentFilesProvider.overrideWith((ref) {
        final files = ref.watch(previewFilesProvider);
        ref.onDispose(() => unawaited(files.names().then(files.delete)));
        return files;
      }),
      // What travels inside the app is published already.
      seedProvider.overrideWith((ref) {}),
      catalogSourceProvider.overrideWith((ref) => PreviewCatalog(ref.watch(server))),
      storyOpenerProvider.overrideWith(
        (ref) => PreviewStoryOpener(
          ref.watch(server),
          ref.watch(catalogStoreProvider),
          ref.watch(contentFilesProvider),
          course: ref.watch(envProvider).course,
        ),
      ),
      leavePreviewProvider.overrideWithValue(leave),
    ];
  }
}

final previewProvider = NotifierProvider<Preview, ProviderContainer?>(Preview.new);
