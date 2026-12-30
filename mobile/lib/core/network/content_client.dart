import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:crypto/crypto.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/network/server.dart';
import 'package:riverpod/riverpod.dart';

/// Reads published files.
class ContentClient {
  ContentClient(this._server);

  final Server _server;

  /// The file that says which catalog a course has now.
  Future<CatalogPointer> pointer(String course) async {
    final path = catalogPointerPath(course);
    return readPublished(path, await _server.get(path), CatalogPointer.fromJson);
  }

  Future<CatalogManifest> manifest(FileRef file) async =>
      readPublished(file.path, await this.file(file), CatalogManifest.fromJson);

  /// A file that never changes, exactly as it was published.
  Future<Uint8List> file(FileRef file) async {
    final bytes = await download(file);
    checkPublished(file, bytes);
    return bytes;
  }

  /// The same, not checked yet. Large files are checked where they are written, away from the screens.
  Future<Uint8List> download(FileRef file, {void Function(int bytes)? onReceived, Future<void>? cancelled}) =>
      _server.get(file.path, onReceived: onReceived, cancelled: cancelled);
}

void checkPublished(FileRef file, List<int> bytes) {
  if (sha256.convert(bytes).toString() != file.sha256) throw IntegrityFailure(file.path);
}

/// Reads a published file. One that has a newer form than this app knows is an [UnsupportedSchemaFailure].
T readPublished<T>(String path, Uint8List bytes, T Function(Json json) read) => readJson(path, bytes, (json) {
  // Before anything else is read: a newer file may look different everywhere else.
  final schema = json['schema']! as int;
  if (schema > publishedSchema) throw UnsupportedSchemaFailure(schema);
  return read(json);
});

final contentClientProvider = Provider<ContentClient>(
  (ref) => ContentClient(Server(ref.watch(dioProvider), ref.watch(envProvider).contentBase)),
);
