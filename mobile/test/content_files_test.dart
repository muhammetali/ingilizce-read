import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/content/content_files.dart';
import 'package:litline/core/network/failures.dart';

void main() {
  late Directory home;
  late FolderFiles files;
  setUp(() {
    home = Directory.systemTemp.createTempSync();
    addTearDown(() => home.deleteSync(recursive: true));
    files = FolderFiles(() async => home);
  });

  final bytes = utf8.encode('{"title": "The Wrong Bus"}');
  final reference = FileRef(
    path: 'v1/stories/s/base-1.json',
    sha256: sha256.convert(bytes).toString(),
    bytes: bytes.length,
  );

  Iterable<String> onDisk() => [
    for (final entry in Directory('${home.path}/${FolderFiles.folderName}').listSync()) entry.path.split('/').last,
  ];

  test('keeps a file under its own name and reads it back', () async {
    await files.put(reference, bytes);
    expect(onDisk(), ['base-1.json']);
    expect(await files.names(), {'base-1.json'});
    expect(await files.open(['base-1.json'], (contents) => utf8.decode(contents.single)), utf8.decode(bytes));
    expect(File(await files.pathOf('base-1.json')).readAsBytesSync(), bytes);
  });

  test('a damaged file is not kept, and the good one from before stays', () async {
    final damaged = Uint8List.fromList(bytes)..[3] ^= 1;
    await expectLater(files.put(reference, damaged), throwsA(isA<IntegrityFailure>()));
    expect(onDisk(), isEmpty);
    await files.put(reference, bytes);
    await expectLater(files.put(reference, damaged), throwsA(isA<IntegrityFailure>()));
    expect(File(await files.pathOf('base-1.json')).readAsBytesSync(), bytes);
  });

  test('knows whether a file lies there as it was published', () async {
    expect(await files.has(reference), isFalse);
    await files.put(reference, bytes);
    expect(await files.has(reference), isTrue);
    File(await files.pathOf('base-1.json')).writeAsBytesSync(Uint8List.fromList(bytes)..[3] ^= 1);
    expect(await files.has(reference), isFalse);
  });

  test('says when the phone cannot keep it, and leaves nothing half written', () async {
    // A folder in its place: the file is written, but cannot take its name.
    Directory('${home.path}/${FolderFiles.folderName}/base-1.json/x').createSync(recursive: true);
    await expectLater(files.put(reference, bytes), throwsA(isA<StorageFailure>()));
    expect(onDisk(), ['base-1.json']);
  });

  test('makes its folder as soon as there is room for it', () async {
    // A file in its place: the folder cannot be made.
    final obstacle = File('${home.path}/${FolderFiles.folderName}')..createSync();
    await expectLater(files.put(reference, bytes), throwsA(isA<StorageFailure>()));
    obstacle.deleteSync();
    await files.put(reference, bytes);
    expect(onDisk(), ['base-1.json']);
  });

  test('a file that is gone is a damaged story', () async {
    await expectLater(files.open(['base-1.json'], (_) => 0), throwsA(isA<IntegrityFailure>()));
  });

  test('what goes wrong while reading comes back as it is', () async {
    await files.put(reference, bytes);
    await expectLater(
      files.open<int>(['base-1.json'], (_) => throw const UnsupportedSchemaFailure(2)),
      throwsA(isA<UnsupportedSchemaFailure>()),
    );
  });

  test('deletes what it is told, and minds no name that is gone already', () async {
    await files.put(reference, bytes);
    await files.delete(['never-there.json', 'base-1.json']);
    expect(await files.names(), isEmpty);
  });

  group('the backup of the phone leaves the folder out', () {
    // A large folder would keep Android from making any backup, and with it the progress of the reader.
    for (final rules in ['backup_rules', 'data_extraction_rules']) {
      test('on Android: $rules', () {
        final xml = File('android/app/src/main/res/xml/$rules.xml').readAsStringSync();
        expect(xml, contains('<exclude domain="file" path="${FolderFiles.folderName}/"/>'));
        // One for each way out of the phone: the secrets of flutter_secure_storage lie there.
        expect('<exclude domain="sharedpref" path="."/>'.allMatches(xml), hasLength(rules == 'backup_rules' ? 1 : 2));
        final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
        expect(manifest, contains('"@xml/$rules"'));
      });
    }

    test('on iOS', () {
      final delegate = File('ios/Runner/AppDelegate.swift').readAsStringSync();
      expect(delegate, contains('appendingPathComponent("${FolderFiles.folderName}"'));
      expect(delegate, contains('isExcludedFromBackup = true'));
    });
  });
}
