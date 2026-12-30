import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/content/catalog_store.dart';
import 'package:litline/core/content/stored_stories.dart';
import 'package:litline/core/network/content_client.dart';
import 'package:litline/core/network/failures.dart';

/// Brings the catalog of this phone to what is published now. Its value is why that was not possible, or null.
/// The catalog that the phone has stays as it is until a new one is complete.
class CatalogSync extends AsyncNotifier<Failure?> {
  @override
  Future<Failure?> build() async {
    final client = ref.watch(contentClientProvider);
    final store = ref.watch(catalogStoreProvider);
    final stored = ref.watch(storedStoriesProvider);
    final course = ref.watch(envProvider).course;
    try {
      final file = (await client.pointer(course)).manifest;
      // Another one, not a newer one: the publisher may have gone back to an earlier version.
      if (file.sha256 != await store.manifestOf(course)) {
        final catalog = await client.manifest(file);
        if (catalog.course != course) throw IntegrityFailure(file.path);
        await store.replace(catalog, manifestSha256: file.sha256, fetchedAt: clock.now());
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
