import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/network/content_client.dart';

/// A catalog, and the hash of the file it was read from.
typedef FoundCatalog = ({CatalogManifest catalog, String sha256});

/// The same, with the file as it came.
typedef FoundFile = ({CatalogManifest catalog, String sha256, Uint8List file});

/// Says what a course offers now.
abstract interface class CatalogSource {
  /// Null when it is still the catalog that was read from the file [known]. Throws a [Failure].
  Future<FoundCatalog?> newest(String course, {required String? known});
}

/// A source whose catalogs are files that were published for good. The phone keeps such a file beside what it read
/// from it, so that a later version of the app can read it again.
abstract interface class CatalogFileSource implements CatalogSource {
  /// As [newest].
  Future<FoundFile?> newestFile(String course, {required String? known});
}

/// What is published for everybody.
class PublishedCatalog implements CatalogFileSource {
  PublishedCatalog(this._client);

  final ContentClient _client;

  @override
  Future<FoundCatalog?> newest(String course, {required String? known}) async {
    final found = await newestFile(course, known: known);
    return found == null ? null : (catalog: found.catalog, sha256: found.sha256);
  }

  @override
  Future<FoundFile?> newestFile(String course, {required String? known}) async {
    final file = (await _client.pointer(course)).manifest;
    // Another one, not a newer one: the publisher may have gone back to an earlier version.
    if (file.sha256 == known) return null;
    final bytes = await _client.file(file);
    return (catalog: readPublished(file.path, bytes, CatalogManifest.fromJson), sha256: file.sha256, file: bytes);
  }
}

final catalogSourceProvider = Provider<CatalogSource>((ref) => PublishedCatalog(ref.watch(contentClientProvider)));
