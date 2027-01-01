import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/content/catalog_store.dart';
import 'package:litline/core/content/content_files.dart';
import 'package:litline/core/content/reader_story.dart';
import 'package:litline/core/content/stored_stories.dart';
import 'package:litline/core/content/story_downloads.dart';
import 'package:litline/core/content/story_files.dart';
import 'package:litline/core/content/story_pack.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/tables.dart';
import 'package:litline/core/error_log.dart';
import 'package:litline/core/network/failures.dart';
import 'package:reader/reader.dart';

/// A story that is ready to be read.
@immutable
class OpenStory {
  const OpenStory({
    required this.row,
    required this.pack,
    required this.story,
    required this.voice,
    required this.shortfall,
    required this.audio,
    required this.words,
  });

  final StoryRow row;
  final StoryPack pack;
  final ReaderStory story;

  /// The voice it is read with.
  final String voice;

  /// Why that is not the voice that was wanted; null when it is.
  final Failure? shortfall;
  final AudioLocation audio;
  final AudioLocation words;
}

/// Opens stories.
abstract interface class StoryOpener {
  /// [wantedVoice] is a code of the catalog; null leaves the choice to it. Throws a [Failure]. Without a network the
  /// story opens as well as the phone can: in an earlier version, or with the voice it has.
  Future<OpenStory> open(String storyId, {String? wantedVoice});

  /// Fetches every file of the story again, whatever lies on the phone, and opens it. Throws a [Failure]; then the
  /// phone still has what it had.
  Future<OpenStory> openAnew(String storyId, {String? wantedVoice});

  /// Opens the story as it lies on the phone, whatever has been published since, and never asks the network. Null when
  /// it is not there or cannot be read.
  Future<OpenStory?> openStored(String storyId, {String? wantedVoice});

  /// Sees to it that the story can be opened without waiting for the network. Throws a [Failure] like [open].
  Future<void> bring(String storyId, {String? wantedVoice});
}

/// From the phone, or from the server when they are not there yet.
class StoredStoryOpener implements StoryOpener {
  StoredStoryOpener(this._ref);

  final Ref _ref;

  @override
  Future<OpenStory> open(String storyId, {String? wantedVoice}) async {
    final (row, wanted) = await _find(storyId, wantedVoice);
    final (voice, shortfall) = await _bring(row, wanted);
    try {
      return await _read(row, voice, shortfall);
    } on IntegrityFailure {
      // What lies on the phone is damaged.
      return _fetchAnew(row, wanted);
    }
  }

  @override
  Future<OpenStory> openAnew(String storyId, {String? wantedVoice}) async {
    final (row, wanted) = await _find(storyId, wantedVoice);
    return _fetchAnew(row, wanted);
  }

  @override
  Future<OpenStory?> openStored(String storyId, {String? wantedVoice}) async {
    final voices = (await _ref.read(storedStoriesProvider).of(storyId)).voices;
    if (voices.isEmpty) return null;
    try {
      final (row, wanted) = await _find(storyId, wantedVoice);
      return await _read(row, voices.contains(wanted) ? wanted : voices.first, null);
    } on IntegrityFailure catch (failure, stack) {
      logError(failure, stack);
      return null;
    }
  }

  Future<OpenStory> _fetchAnew(StoryRow row, String wanted) async {
    await _ref.read(storyDownloadsProvider.notifier).fetch(row.id, row.files, wanted, anew: true);
    return _read(row, wanted, null);
  }

  @override
  Future<void> bring(String storyId, {String? wantedVoice}) async {
    final (row, wanted) = await _find(storyId, wantedVoice);
    await _bring(row, wanted);
  }

  Future<(StoryRow, String voice)> _find(String storyId, String? wantedVoice) async {
    final catalog = _ref.read(catalogStoreProvider);
    final row = await catalog.story(storyId);
    if (row == null) throw IntegrityFailure(storyId);
    final standard = await catalog.standardVoice(_ref.read(envProvider).course);
    return (row, row.files.voiceFor(wanted: wantedVoice, standard: standard));
  }

  /// Sees to the files and says with which voice the story can be read, and why not with the wanted one.
  Future<(String voice, Failure? shortfall)> _bring(StoryRow row, String wanted) async {
    final stored = _ref.read(storedStoriesProvider);
    if ((await stored.of(row.id)).has(row.files, wanted)) return (wanted, null);
    try {
      await _ref.read(storyDownloadsProvider.notifier).fetch(row.id, row.files, wanted);
      return (wanted, null);
    } on CancelledFailure {
      rethrow;
    } on Failure catch (failure) {
      final voices = (await stored.of(row.id)).voices;
      if (voices.isEmpty) rethrow;
      return voices.contains(wanted) ? (wanted, null) : (voices.first, failure);
    }
  }

  Future<OpenStory> _read(StoryRow row, String voice, Failure? shortfall) async {
    final files = _ref.read(contentFilesProvider);
    final stored = await _ref.read(storedStoriesProvider).of(row.id);
    // Seen a moment ago, and gone now: the catalog let the story go meanwhile, or the reader took it off the phone.
    DownloadRow there(DownloadRow? file) => file ?? (throw IntegrityFailure(row.id));
    DownloadRow ofVoice(DownloadKind kind) => there(stored.ofVoice(kind, voice));
    final base = there(stored[DownloadKind.base]);
    final audio = ofVoice(DownloadKind.audio);
    final wordsAudio = ofVoice(DownloadKind.wordsAudio);
    final pack = await files.open([
      base.name,
      there(stored[DownloadKind.support]).name,
      ofVoice(DownloadKind.timings).name,
      ofVoice(DownloadKind.words).name,
    ], StoryPack.read);
    if (!pack.madeFor(base: base.sha256, audio: audio.sha256, wordsAudio: wordsAudio.sha256)) {
      throw IntegrityFailure(row.id);
    }
    return OpenStory(
      row: row,
      pack: pack,
      story: readerStory(pack),
      voice: voice,
      shortfall: shortfall,
      audio: FileAudio(await files.pathOf(audio.name)),
      words: FileAudio(await files.pathOf(wordsAudio.name)),
    );
  }
}

final storyOpenerProvider = Provider<StoryOpener>(StoredStoryOpener.new);
