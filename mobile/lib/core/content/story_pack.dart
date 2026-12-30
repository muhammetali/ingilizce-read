import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:litline/core/network/content_client.dart';
import 'package:litline/core/network/failures.dart';

/// Everything about a story but its sound: what it says, its help in the reader's language, and when each word sounds.
class StoryPack {
  /// Throws an [IntegrityFailure] when the four do not belong together.
  StoryPack.checked({required this.base, required this.support, required this.timings, required this.words}) {
    _check();
  }

  /// Reads the four files, in this order.
  factory StoryPack.read(List<Uint8List> contents) {
    final [base, support, timings, words] = contents;
    return StoryPack.checked(
      base: readPublished('base', base, BaseLayer.fromJson),
      support: readPublished('support', support, SupportLayer.fromJson),
      timings: readPublished('timings', timings, Timings.fromJson),
      words: readPublished('words', words, WordClips.fromJson),
    );
  }

  final BaseLayer base;
  final SupportLayer support;
  final Timings timings;
  final WordClips words;

  /// Whether the help, the times and the recordings were made for these files. The layers name them by the first part
  /// of their hash.
  bool madeFor({required String base, required String audio, required String wordsAudio}) =>
      [support.baseHash, timings.baseHash, words.baseHash].every(base.startsWith) &&
      audio.startsWith(timings.audioHash) &&
      wordsAudio.startsWith(words.audioHash);

  void _check() {
    final sameStory = {base.storyId, support.storyId, timings.storyId, words.storyId}.length == 1;
    final lengths = {
      base.sentences.length,
      support.sentences.length,
      timings.sentences.length,
      words.sentences.length,
    }.length;
    final fits =
        sameStory &&
        timings.voice == words.voice &&
        lengths == 1 &&
        base.questions.length == support.questions.length &&
        base.questions.every((question) => question.evidenceSentence < base.sentences.length) &&
        support.vocabItems.every(_wordFits) &&
        Iterable<int>.generate(base.sentences.length).every(_sentenceFits);
    if (!fits) throw IntegrityFailure(base.storyId);
  }

  bool _wordFits(SupportVocabItem item) =>
      item.sentenceIndex < base.sentences.length && item.tokenIndex < base.sentences[item.sentenceIndex].tokens.length;

  bool _sentenceFits(int index) {
    final sentence = base.sentences[index];
    final help = support.sentences[index];
    final words = {
      sentence.tokens.length,
      help.tokens.length,
      timings.sentences[index].tokens.length,
      this.words.sentences[index].length,
    };
    return words.length == 1 && sentence.chunks.length == help.chunks.length;
  }
}
