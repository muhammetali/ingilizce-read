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

  /// Everything that the reader and the quiz look up by a number is there. They read without asking again: a pack
  /// that got past here and did not hold together would stop them with an error that no screen knows.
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
        base.paragraphs.every((paragraph) => paragraph.every(_isSentence)) &&
        base.questions.length == support.questions.length &&
        base.questions.every(
          (question) => _isSentence(question.evidenceSentence) && _isIn(question.answer, question.options.length),
        ) &&
        support.vocabItems.every(_wordFits) &&
        // [start, end]
        words.clips.every((clip) => clip.length == 2) &&
        Iterable<int>.generate(base.sentences.length).every(_sentenceFits);
    if (!fits) throw IntegrityFailure(base.storyId);
  }

  static bool _isIn(int index, int length) => index >= 0 && index < length;

  bool _isSentence(int index) => _isIn(index, base.sentences.length);

  bool _wordFits(SupportVocabItem item) =>
      _isSentence(item.sentenceIndex) &&
      _isIn(item.tokenIndex, base.sentences[item.sentenceIndex].tokens.length) &&
      _isIn(item.answer, item.options.length);

  bool _sentenceFits(int index) {
    final sentence = base.sentences[index];
    final help = support.sentences[index];
    final times = timings.sentences[index].tokens;
    final sounds = this.words.sentences[index];
    final words = sentence.tokens.length;
    // The places are counted in characters, as the publisher counts them.
    final characters = sentence.text.runes.length;
    var end = 0;
    bool inItsPlace(BaseToken token) {
      // In the order of the text, none inside another.
      final fits = token.start >= end && token.end >= token.start && token.end <= characters;
      end = token.end;
      return fits;
    }

    return {words, help.tokens.length, times.length, sounds.length}.length == 1 &&
        sentence.chunks.length == help.chunks.length &&
        sentence.tokens.every(inItsPlace) &&
        sentence.chunks.every((chunk) => _isIn(chunk.startToken, words) && _isIn(chunk.endToken, words)) &&
        sentence.chunks.every((chunk) => chunk.startToken <= chunk.endToken) &&
        // [word, start, end]
        times.every((time) => time.length == 3) &&
        sounds.every((clip) => _isIn(clip, this.words.clips.length));
  }
}
