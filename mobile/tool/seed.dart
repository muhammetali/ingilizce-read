import 'dart:convert';
import 'dart:io';

import 'package:litline/core/config/env.dart';
import 'package:litline/core/content/seed.dart';
import 'package:litline/core/network/content_client.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/network/server.dart';

/// Fetches the stories that travel inside the app, from the address that the app itself will ask.
/// `make seed` runs this in mobile/ with the file of the environment.
Future<void> main(List<String> arguments) async {
  final values = jsonDecode(File(arguments.single).readAsStringSync()) as Map<String, Object?>;
  final env = Env.from(values.cast());
  final dio = newDio();
  try {
    final files = await writeSeed(ContentClient(Server(dio, env.contentBase)), env.course, Directory(seedFolder));
    stdout.writeln('$files files from ${env.contentBase} are in mobile/$seedFolder.');
  } on Failure catch (failure) {
    stderr.writeln('Nothing was changed: $failure (${env.contentBase})');
    exitCode = 1;
  } finally {
    dio.close();
  }
}

/// Fills [target] anew and returns the number of files. As long as one of them is missing, it stays as it was.
/// The hidden file that keeps the folder in the repository stays too: the app names the folder in its pubspec.
Future<int> writeSeed(ContentClient client, String course, Directory target) async {
  final pointer = await client.pointer(course);
  final catalog = await client.manifest(pointer.manifest);
  final contents = <String, List<int>>{seedPointer: utf8.encode(jsonEncode(pointer.toJson()))};
  final files = [pointer.manifest, for (final needed in seedOf(catalog).values.expand((files) => files)) needed.file];
  for (final file in files) {
    contents[fileName(file)] = await client.file(file);
  }
  target.createSync(recursive: true);
  for (final old in target.listSync().whereType<File>()) {
    if (!old.uri.pathSegments.last.startsWith('.')) old.deleteSync();
  }
  for (final MapEntry(key: name, value: bytes) in contents.entries) {
    File('${target.path}/$name').writeAsBytesSync(bytes);
  }
  return contents.length;
}
