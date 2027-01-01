import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/asked_again.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/content/catalog_source.dart';
import 'package:litline/core/content/catalog_store.dart';
import 'package:litline/core/content/stored_stories.dart';
import 'package:litline/core/network/failures.dart';

/// Brings the catalog of this phone to what the course offers now. Its value is why that was not possible, or null.
/// The catalog that the phone has stays as it is until a new one is complete.
class CatalogSync extends AsyncNotifier<Failure?> with AskedAgain {
  @override
  Future<Failure?> build() async {
    askAgainOnReturn();
    final source = ref.watch(catalogSourceProvider);
    final store = ref.watch(catalogStoreProvider);
    final stored = ref.watch(storedStoriesProvider);
    final course = ref.watch(envProvider).course;
    try {
      final known = (await store.stateOf(course))?.manifestSha256;
      final (found, file) = switch (source) {
        CatalogFileSource() => switch (await source.newestFile(course, known: known)) {
          (:final catalog, :final sha256, :final file) => ((catalog: catalog, sha256: sha256), file),
          null => (null, null),
        },
        _ => (await source.newest(course, known: known), null),
      };
      if (found case (:final catalog, :final sha256)) {
        if (catalog.course != course) throw IntegrityFailure(sha256);
        await store.replace(catalog, manifestSha256: sha256, fetchedAt: clock.now(), file: file);
      }
      await stored.removeUnpublished();
      return null;
    } on Failure catch (failure) {
      return failure;
    }
  }
}

/// Looked for when the library opens, and again when the reader comes back to the app ([AskedAgain]) or pulls the list
/// down.
final catalogSyncProvider = AsyncNotifierProvider<CatalogSync, Failure?>(CatalogSync.new, retry: (_, _) => null);
