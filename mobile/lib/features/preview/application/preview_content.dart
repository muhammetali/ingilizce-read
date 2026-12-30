import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:crypto/crypto.dart';
import 'package:litline/core/content/catalog_source.dart';
import 'package:litline/core/content/catalog_store.dart';
import 'package:litline/core/content/content_files.dart';
import 'package:litline/core/content/reader_story.dart';
import 'package:litline/core/content/seed.dart';
import 'package:litline/core/content/story_files.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/content/story_pack.dart';
import 'package:litline/core/network/content_client.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/network/server.dart';
import 'package:reader/reader.dart';

/// The catalog with the stories under review.
class PreviewCatalog implements CatalogSource {
  PreviewCatalog(this._server);

  /// The API, with the token of the staff.
  final Server _server;

  @override
  Future<FoundCatalog?> newest(String course, {required String? known}) async {
    final address = Uri(path: previewCatalogPath, queryParameters: {'course': course}).toString();
    final bytes = await _server.get(address);
    final hash = sha256.convert(bytes).toString();
    if (hash == known) return null;
    return (catalog: readPublished(address, bytes, CatalogManifest.fromJson), sha256: hash);
  }
}

/// Opens stories as they are at this moment, asking for them anew every time.
class PreviewStoryOpener implements StoryOpener {
  PreviewStoryOpener(this._server, this._catalog, this._files, {required this._course});

  final Server _server;
  final CatalogStore _catalog;
  final ContentFiles _files;
  final String _course;

  /// Without it the player of the iPhone does not know what it has before it.
  static const _soundEnding = '.m4a';

  @override
  Future<OpenStory> open(String storyId, {String? wantedVoice}) async {
    final row = await _catalog.story(storyId);
    if (row == null) throw IntegrityFailure(storyId);
    final voice = row.files.voiceFor(wanted: wantedVoice, standard: await _catalog.standardVoice(_course));
    // One answer holds all layers of a voice, so all of them have this address in the preview's catalog.
    final address = row.files.narrations[voice]!.timings.path;
    final preview = readJson(address, await _server.get(address), StoryPreview.fromJson);
    final pack = StoryPack.checked(
      base: preview.base2,
      support: preview.support,
      timings: preview.timings,
      words: preview.words,
    );
    final [audio, words] = await Future.wait([_sound(preview.audioUrl), _sound(preview.wordsAudioUrl)]);
    return OpenStory(
      row: row,
      pack: pack,
      story: readerStory(pack),
      voice: voice,
      shortfall: null,
      audio: audio,
      words: words,
    );
  }

  @override
  Future<OpenStory> openAnew(String storyId, {String? wantedVoice}) => open(storyId, wantedVoice: wantedVoice);

  /// Nothing is kept for later.
  @override
  Future<OpenStory?> openStored(String storyId, {String? wantedVoice}) async => null;

  @override
  Future<void> bring(String storyId, {String? wantedVoice}) async {}

  Future<AudioLocation> _sound(String address) async {
    final Uint8List bytes = await _server.get(address);
    final hash = sha256.convert(bytes).toString();
    final file = FileRef(path: '$hash$_soundEnding', sha256: hash, bytes: bytes.length);
    await _files.put(file, bytes);
    return FileAudio(await _files.pathOf(fileName(file)));
  }
}
