import 'dart:convert';
import 'dart:io';

import 'package:api_client/api_client.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/content/seed.dart';
import 'package:litline/core/network/content_client.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/network/server.dart';

import '../tool/seed.dart';
import 'support/fake_content.dart';

/// A catalog with [stories] stories, all of whose files can be fetched.
Json published(FakeContent content, {required int stories}) => catalog((json) {
  final sample = jsonEncode(storyOf(json));
  final unit = (json['units']! as List<Object?>).single! as Json;
  final all = [
    for (var number = 1; number <= stories; number++)
      _withFiles(content, jsonDecode(sample) as Json, 'story-$number')..['order'] = number,
  ];
  json['stories'] = all;
  unit['stories'] = [for (final story in all) story['id']];
});

/// The story under another [id], with a file of its own behind every reference.
Json _withFiles(FakeContent content, Json story, String id) {
  void visit(Object? part) {
    if (part is! Json) return;
    if (part['path'] case final String path) {
      final name = path.split('/').last;
      final bytes = utf8.encode('$name of $id');
      final hash = sha256.convert(bytes).toString();
      final fresh = 'v1/stories/$id/${name.replaceFirst(RegExp(r'[0-9a-f]{16}\.'), '${hash.substring(0, 16)}.')}';
      content.files[fresh] = bytes;
      part.addAll({'path': fresh, 'sha256': hash, 'bytes': bytes.length});
    } else {
      part.values.forEach(visit);
    }
  }

  visit(story['files']);
  return story..['id'] = id;
}

void main() {
  late FakeContent content;
  late ContentClient client;
  late Directory folder;

  setUp(() {
    content = FakeContent();
    client = ContentClient(Server(Dio()..httpClientAdapter = content, Uri.parse('http://test/content')));
    final parent = Directory.systemTemp.createTempSync();
    addTearDown(() => parent.deleteSync(recursive: true));
    folder = Directory('${parent.path}/seed');
  });

  Map<String, List<int>> inside() => {
    for (final file in folder.listSync().cast<File>()) file.uri.pathSegments.last: file.readAsBytesSync(),
  };

  test('the catalog and the first stories come along as they were published', () async {
    final hash = content.publish(published(content, stories: seedStories + 1));
    final count = await writeSeed(client, course, folder);

    final files = inside();
    expect(files.length, count);
    final pointer = CatalogPointer.fromJson(jsonDecode(utf8.decode(files[seedPointer]!)) as Json);
    expect(pointer.manifest.sha256, hash);
    final manifest = files[seedName(pointer.manifest)]!;
    expect(sha256.convert(manifest).toString(), hash);

    final stories = CatalogManifest.fromJson(jsonDecode(utf8.decode(manifest)) as Json).stories;
    expect(stories, hasLength(seedStories + 1));
    for (final story in stories.take(seedStories)) {
      final voice = story.files.narrations['en-us-1']!;
      for (final file in [
        ...[story.files.base2, story.files.support],
        ...[voice.audio, voice.timings, voice.wordsAudio, voice.words],
      ]) {
        expect(sha256.convert(files[seedName(file)]!).toString(), file.sha256);
      }
    }
    // The pointer, the catalog and six files of each story: nothing of another voice or of a later story.
    expect(count, 2 + 6 * seedStories);
  });

  test('a course with fewer stories brings those it has', () async {
    content.publish(published(content, stories: 1));
    expect(await writeSeed(client, course, folder), 2 + 6);
  });

  test('what was there before goes away', () async {
    folder.createSync();
    File('${folder.path}/old.json').writeAsStringSync('{}');
    content.publish(published(content, stories: 1));
    await writeSeed(client, course, folder);
    expect(inside(), isNot(contains('old.json')));
  });

  test('a file that is missing or damaged leaves the folder as it was', () async {
    folder.createSync();
    File('${folder.path}/old.json').writeAsStringSync('{}');
    content.publish(published(content, stories: 2));
    final path = content.files.keys.lastWhere((path) => path.contains('support'));

    content.files[path] = utf8.encode('something else');
    await expectLater(writeSeed(client, course, folder), throwsA(isA<IntegrityFailure>()));
    content.files.remove(path);
    await expectLater(writeSeed(client, course, folder), throwsA(isA<ServerFailure>()));
    expect(inside().keys, ['old.json']);
  });
}
