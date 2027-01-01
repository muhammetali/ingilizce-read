import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/content/seed.dart';
import 'package:litline/core/network/content_client.dart';
import 'package:litline/core/network/failures.dart';
import 'package:path_provider/path_provider.dart';

/// The folder with the files of the stories.
abstract interface class ContentFiles {
  /// Checks [bytes] and keeps them. The file is there completely or not at all.
  /// Throws an [IntegrityFailure] or a [StorageFailure].
  Future<void> put(FileRef file, Uint8List bytes);

  /// Whether the file lies there as it was published: all of it, and nothing changed since.
  Future<bool> has(FileRef file);

  /// Hands the contents of [names] to [read], away from the screens. Throws an [IntegrityFailure] when one of them is
  /// not there.
  Future<T> open<T>(List<String> names, T Function(List<Uint8List> contents) read);

  Future<String> pathOf(String name);
  Future<Set<String>> names();
  Future<void> delete(Iterable<String> names);
}

class FolderFiles implements ContentFiles {
  FolderFiles(Future<Directory> Function() open) : _open = open;

  /// Both platforms leave this folder out of the backup of the phone: AppDelegate.swift and backup_rules.xml.
  static const folderName = 'content';

  final Future<Directory> Function() _open;
  Future<Directory>? _made;

  /// Throws a [StorageFailure] when it cannot be made. The next one who needs it tries again.
  Future<Directory> get _folder async {
    try {
      return await (_made ??= _make());
    } on FileSystemException {
      _made = null;
      throw const StorageFailure();
    }
  }

  Future<Directory> _make() async => Directory('${(await _open()).path}/$folderName').create(recursive: true);

  @override
  Future<String> pathOf(String name) async => '${(await _folder).path}/$name';

  @override
  Future<void> put(FileRef file, Uint8List bytes) async {
    final path = await pathOf(fileName(file));
    await Isolate.run(() => _write(file, bytes, path));
  }

  static void _write(FileRef file, Uint8List bytes, String path) {
    checkPublished(file, bytes);
    final draft = File('$path.part');
    try {
      draft
        ..writeAsBytesSync(bytes, flush: true)
        ..renameSync(path);
    } on FileSystemException {
      try {
        draft.deleteSync();
      } on FileSystemException {
        // It was never made.
      }
      throw const StorageFailure();
    }
  }

  @override
  Future<bool> has(FileRef file) async {
    final path = await pathOf(fileName(file));
    // Most of the time it is not there, and nothing has to be read.
    return await File(path).exists() && await Isolate.run(() => _isThere(file, path));
  }

  static bool _isThere(FileRef file, String path) {
    try {
      checkPublished(file, File(path).readAsBytesSync());
      return true;
    } on FileSystemException {
      return false;
    } on IntegrityFailure {
      return false;
    }
  }

  @override
  Future<T> open<T>(List<String> names, T Function(List<Uint8List> contents) read) async {
    final folder = (await _folder).path;
    return Isolate.run(() => read([for (final name in names) _read(folder, name)]));
  }

  static Uint8List _read(String folder, String name) {
    try {
      return File('$folder/$name').readAsBytesSync();
    } on FileSystemException {
      throw IntegrityFailure(name);
    }
  }

  @override
  Future<Set<String>> names() async => {await for (final entry in (await _folder).list()) entry.path.split('/').last};

  @override
  Future<void> delete(Iterable<String> names) async {
    for (final name in names) {
      try {
        await File(await pathOf(name)).delete();
      } on FileSystemException {
        // Gone already, or left for the next start.
      }
    }
  }
}

final contentFilesProvider = Provider<ContentFiles>((ref) => FolderFiles(getApplicationSupportDirectory));
