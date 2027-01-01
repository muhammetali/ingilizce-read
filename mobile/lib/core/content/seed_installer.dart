import 'package:api_client/api_client.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/content/catalog_store.dart';
import 'package:litline/core/content/content_files.dart';
import 'package:litline/core/content/seed.dart';
import 'package:litline/core/content/stored_stories.dart';
import 'package:litline/core/network/content_client.dart';
import 'package:litline/core/network/failures.dart';

/// Puts the stories that travel inside the app in their place, when they are newer than what the phone has.
class SeedInstaller {
  SeedInstaller(this._bundle, this._catalog, this._files, this._stored);

  final AssetBundle _bundle;
  final CatalogStore _catalog;
  final ContentFiles _files;
  final StoredStories _stored;

  Future<void> install(String course) async {
    final Uint8List bytes;
    try {
      bytes = await _load(seedPointer);
    } on FlutterError {
      // This build was made without `make seed`. The catalog comes from the server.
      return;
    }
    final pointer = readPublished(seedPointer, bytes, CatalogPointer.fromJson);
    if (pointer.course != course) throw IntegrityFailure(pointer.manifest.path);
    final known = await _catalog.stateOf(course);
    if (known != null && pointer.version <= known.version) return;
    final file = pointer.manifest;
    final manifest = await _load(fileName(file));
    final catalog = readPublished(file.path, manifest, CatalogManifest.fromJson);
    // The server has been heard since, and offers less: the publisher has gone back to an earlier version.
    if (known != null && !catalog.generatedAt.isAfter(known.fetchedAt)) return;
    for (final MapEntry(key: story, value: files) in seedOf(catalog).entries) {
      await Future.wait([
        for (final needed in files) _load(fileName(needed.file)).then((bytes) => _files.put(needed.file, bytes)),
      ]);
      await _stored.add(story.id, story.files, files);
    }
    // Last, so that an app that is stopped in between begins anew.
    await _catalog.replace(catalog, manifestSha256: file.sha256, fetchedAt: clock.now(), file: manifest);
    // Only what a newer catalog has let go of. A phone that knew no catalog may have forgotten a newer one than this,
    // with stories that the reader downloaded: what is not published any more is for the server to say.
    if (known != null) await _stored.removeUnpublished();
  }

  Future<Uint8List> _load(String name) async => Uint8List.sublistView(await _bundle.load('$seedFolder/$name'));
}

final seedBundleProvider = Provider<AssetBundle>((ref) => rootBundle);

/// Its value is there when the phone has a catalog, or cannot get one from the app itself.
final seedProvider = FutureProvider<void>((ref) {
  final installer = SeedInstaller(
    ref.watch(seedBundleProvider),
    ref.watch(catalogStoreProvider),
    ref.watch(contentFilesProvider),
    ref.watch(storedStoriesProvider),
  );
  return installer.install(ref.watch(envProvider).course);
}, retry: (_, _) => null);
