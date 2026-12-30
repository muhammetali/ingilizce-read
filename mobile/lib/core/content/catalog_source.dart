import 'package:api_client/api_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/network/content_client.dart';

/// A catalog, and the hash of the file it was read from.
typedef FoundCatalog = ({CatalogManifest catalog, String sha256});

/// Says what a course offers now.
abstract interface class CatalogSource {
  /// Null when it is still the catalog that was read from the file [known]. Throws a [Failure].
  Future<FoundCatalog?> newest(String course, {required String? known});
}

/// What is published for everybody.
class PublishedCatalog implements CatalogSource {
  PublishedCatalog(this._client);

  final ContentClient _client;

  @override
  Future<FoundCatalog?> newest(String course, {required String? known}) async {
    final file = (await _client.pointer(course)).manifest;
    // Another one, not a newer one: the publisher may have gone back to an earlier version.
    return file.sha256 == known ? null : (catalog: await _client.manifest(file), sha256: file.sha256);
  }
}

final catalogSourceProvider = Provider<CatalogSource>((ref) => PublishedCatalog(ref.watch(contentClientProvider)));
