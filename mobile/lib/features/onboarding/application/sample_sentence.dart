import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/content/catalog_store.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/network/failures.dart';
import 'package:reader/reader.dart';

/// As many words fit on one line of a small phone.
const _shortEnough = 6;

/// A sentence that shows a new reader what reading looks like here: a short one from the first story, with its
/// translation. Null when there is no story to take it from.
final sampleSentenceProvider = FutureProvider<ReaderSentence?>((ref) async {
  final first = await ref.watch(catalogStoreProvider).firstStory(ref.watch(envProvider).course);
  if (first == null) return null;
  try {
    final sentences = (await ref.watch(storyOpenerProvider).open(first.id)).story.sentences;
    return sentences.where((sentence) => sentence.tokens.length <= _shortEnough).firstOrNull ?? sentences.first;
  } on Failure {
    return null;
  }
}, retry: (_, _) => null);
