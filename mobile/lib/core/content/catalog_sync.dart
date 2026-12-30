import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/content/catalog_source.dart';
import 'package:litline/core/content/catalog_store.dart';
import 'package:litline/core/content/stored_stories.dart';
import 'package:litline/core/network/failures.dart';

/// Brings the catalog of this phone to what the course offers now. Its value is why that was not possible, or null.
/// The catalog that the phone has stays as it is until a new one is complete.
class CatalogSync extends AsyncNotifier<Failure?> {
  @override
  Future<Failure?> build() async {
    final source = ref.watch(catalogSourceProvider);
    final store = ref.watch(catalogStoreProvider);
    final stored = ref.watch(storedStoriesProvider);
    final course = ref.watch(envProvider).course;
    try {
      final found = await source.newest(course, known: (await store.stateOf(course))?.manifestSha256);
      if (found case (:final catalog, :final sha256)) {
        if (catalog.course != course) throw IntegrityFailure(sha256);
        await store.replace(catalog, manifestSha256: sha256, fetchedAt: clock.now());
      }
      await stored.removeUnpublished();
      return null;
    } on Failure catch (failure) {
      return failure;
    }
  }

  /// Looks again and ends when that is done. A look that is still under way is not started a second time.
  Future<void> again() {
    if (!state.isLoading) ref.invalidateSelf();
    return future;
  }
}

/// Not tried again by itself: the reader pulls the list down, or opens the app the next time.
final catalogSyncProvider = AsyncNotifierProvider<CatalogSync, Failure?>(CatalogSync.new, retry: (_, _) => null);
