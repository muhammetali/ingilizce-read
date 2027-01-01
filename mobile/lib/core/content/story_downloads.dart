import 'dart:async';

import 'package:api_client/api_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/content/content_files.dart';
import 'package:litline/core/content/seed.dart';
import 'package:litline/core/content/stored_stories.dart';
import 'package:litline/core/content/story_files.dart';
import 'package:litline/core/network/content_client.dart';
import 'package:litline/core/network/failures.dart';
import 'package:pool/pool.dart';

/// Fetches stories. Its value says which are on their way, and how much of each is there, from 0 to 1.
class StoryDownloads extends Notifier<Map<String, double>> {
  /// How many stories at a time.
  static const atOnce = 2;

  final _pool = Pool(atOnce);
  final _running = <String, ({String voice, Future<void> done, Completer<void> cancelled})>{};

  @override
  Map<String, double> build() {
    ref.onDispose(() {
      for (final download in _running.values) {
        _cancel(download.cancelled);
      }
    });
    return const {};
  }

  /// Ends when everything that the story needs to be read with [voice] is on the phone. Throws a [Failure] when that
  /// is not possible; then the story is read as before, and the files that did arrive wait in the folder for the next
  /// try, unless the phone is full. What is on the phone already is not fetched again, unless [anew].
  Future<void> fetch(String storyId, StoryFiles files, String voice, {bool anew = false}) async {
    for (var running = _running[storyId]; running != null; running = _running[storyId]) {
      if (running.voice == voice && !anew) return running.done;
      // One after the other: both bring the text.
      await running.done.then((_) {}, onError: (_) {});
    }
    final cancelled = Completer<void>();
    final done = _pool.withResource(() => _fetch(storyId, files, voice, cancelled, anew: anew));
    _running[storyId] = (voice: voice, done: done, cancelled: cancelled);
    _show(storyId, 0);
    try {
      await done;
    } finally {
      _running.remove(storyId);
      _show(storyId, null);
    }
  }

  void cancel(String storyId) {
    if (_running[storyId] case final download?) _cancel(download.cancelled);
  }

  Future<void> _fetch(
    String storyId,
    StoryFiles files,
    String voice,
    Completer<void> cancelled, {
    required bool anew,
  }) async {
    if (cancelled.isCompleted) throw const CancelledFailure();
    final client = ref.read(contentClientProvider);
    final folder = ref.read(contentFilesProvider);
    final stored = ref.read(storedStoriesProvider);
    final there = await stored.of(storyId);
    final wanted = [
      for (final needed in files.neededFor(voice))
        if (anew || there.ofVoice(needed.kind, needed.voice)?.sha256 != needed.file.sha256) needed,
    ];
    // A try that broke off left its files in the folder without a note. Those that are whole are not fetched a second
    // time. They are looked at again here, because nothing else says that they are what was published.
    final missing = [
      for (final needed in wanted)
        if (anew || !await folder.has(needed.file)) needed,
    ];
    final total = missing.fold(0, (sum, needed) => sum + needed.file.bytes);
    final received = List.filled(missing.length, 0);
    try {
      try {
        await Future.wait(eagerError: true, [
          for (final (index, needed) in missing.indexed)
            client
                .download(
                  needed.file,
                  cancelled: cancelled.future,
                  onReceived: (bytes) {
                    received[index] = bytes;
                    _show(storyId, received.fold(0, (sum, bytes) => sum + bytes) / total);
                  },
                )
                .then((bytes) => folder.put(needed.file, bytes)),
        ]);
      } on Object {
        // The rest is of no use alone.
        _cancel(cancelled);
        rethrow;
      }
      await stored.add(storyId, files, wanted);
    } on StorageFailure {
      // The phone is full, and cannot write down what the reader does either. Here the files do not wait for the next
      // try: they give back the room they took.
      await stored.release([for (final needed in wanted) fileName(needed.file)]);
      rethrow;
    }
  }

  /// Null when it is over.
  void _show(String storyId, double? progress) {
    if (!ref.mounted) return;
    state = {
      for (final entry in state.entries)
        if (entry.key != storyId) entry.key: entry.value,
      storyId: ?progress,
    };
  }

  static void _cancel(Completer<void> cancelled) {
    if (!cancelled.isCompleted) cancelled.complete();
  }
}

final storyDownloadsProvider = NotifierProvider<StoryDownloads, Map<String, double>>(StoryDownloads.new);
