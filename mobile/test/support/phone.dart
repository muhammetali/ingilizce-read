import 'package:api_client/api_client.dart';

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show BatchedStatements, QueryExecutor, QueryInterceptor;
import 'package:drift/native.dart' show SqliteException;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/content/content_files.dart';
import 'package:litline/core/content/seed.dart';
import 'package:litline/core/network/content_client.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/features/preview/application/preview_token.dart';

import 'fake_content.dart';

/// The folder of the stories without a disk. Widget tests need it: their clock does not wait for a real one.
class MemoryFiles implements ContentFiles {
  final contents = <String, Uint8List>{};

  /// When set, nothing can be kept.
  bool full = false;

  @override
  Future<void> put(FileRef file, Uint8List bytes) async {
    checkPublished(file, bytes);
    if (full) throw const StorageFailure();
    contents[fileName(file)] = bytes;
  }

  @override
  Future<bool> has(FileRef file) async {
    final bytes = contents[fileName(file)];
    return bytes != null && sha256.convert(bytes).toString() == file.sha256;
  }

  @override
  Future<T> open<T>(List<String> names, T Function(List<Uint8List> contents) read) async =>
      read([for (final name in names) contents[name] ?? (throw IntegrityFailure(name))]);

  @override
  Future<String> pathOf(String name) async => name;

  @override
  Future<Set<String>> names() async => contents.keys.toSet();

  @override
  Future<void> delete(Iterable<String> names) async => names.forEach(contents.remove);
}

/// What the database is written to. The limit that SQLite has for its file leaves room in the pages that are there; here
/// a full disk takes nothing at all.
class Disk extends QueryInterceptor {
  bool full = false;

  Future<T> _write<T>(Future<T> Function() write) =>
      full ? Future.error(SqliteException(extendedResultCode: 13, message: 'database or disk is full')) : write();

  @override
  Future<int> runInsert(QueryExecutor executor, String statement, List<Object?> args) =>
      _write(() => super.runInsert(executor, statement, args));

  @override
  Future<int> runUpdate(QueryExecutor executor, String statement, List<Object?> args) =>
      _write(() => super.runUpdate(executor, statement, args));

  @override
  Future<int> runDelete(QueryExecutor executor, String statement, List<Object?> args) =>
      _write(() => super.runDelete(executor, statement, args));

  @override
  Future<void> runBatched(QueryExecutor executor, BatchedStatements statements) =>
      _write(() => super.runBatched(executor, statements));

  /// Some rows are written by a statement that gives them back.
  @override
  Future<List<Map<String, Object?>>> runSelect(QueryExecutor executor, String statement, List<Object?> args) =>
      statement.startsWith('INSERT')
      ? _write(() => super.runSelect(executor, statement, args))
      : super.runSelect(executor, statement, args);
}

/// The safe place of the phone for the token of the staff.
class MemoryToken implements PreviewToken {
  MemoryToken([this.token]);

  String? token;

  /// When set, the phone refuses.
  bool broken = false;

  @override
  Future<String?> read() async => broken ? throw const StorageFailure() : token;

  @override
  Future<void> write(String token) async => broken ? throw const StorageFailure() : this.token = token;
}

/// What was built into the app, by the names in the folder of the seed.
class SeedBundle extends CachingAssetBundle {
  SeedBundle([this.contents = const {}]);

  final Map<String, List<int>> contents;

  @override
  Future<ByteData> load(String key) async {
    final bytes = contents[key.replaceFirst('$seedFolder/', '')];
    if (bytes == null) throw FlutterError('Unable to load asset: "$key".');
    return ByteData.sublistView(Uint8List.fromList(bytes));
  }
}

/// What `make seed` would have put into the app when [catalog] was published.
SeedBundle seedFrom(FakeContent content, Json catalog) {
  content.publish(catalog);
  List<int> published(FileRef file) => content.files[file.path]!;
  final pointer = CatalogPointer.fromJson(jsonDecode(utf8.decode(content.files[catalogPointerPath(course)]!)) as Json);
  final needed = seedOf(CatalogManifest.fromJson(catalog)).values.expand((files) => files);
  return SeedBundle({
    seedPointer: utf8.encode(jsonEncode(pointer.toJson())),
    fileName(pointer.manifest): published(pointer.manifest),
    for (final (kind: _, voice: _, :file) in needed) fileName(file): published(file),
  });
}
