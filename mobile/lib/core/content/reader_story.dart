import 'package:api_client/api_client.dart';
import 'package:litline/core/content/story_pack.dart';
import 'package:reader/reader.dart';

/// Turns the published layers of a story into what the reader package shows.
ReaderStory readerStory(StoryPack pack) {
  final StoryPack(:base, :support, :timings, :words) = pack;
  final clips = [for (final span in words.clips) AudioClip(from: _ms(span.first), to: _ms(span.last))];
  return ReaderStory(
    title: base.title,
    supportTitle: support.title,
    paragraphs: base.paragraphs,
    sentences: [
      for (var i = 0; i < base.sentences.length; i++)
        _sentence(base.sentences[i], support.sentences[i], timings.sentences[i], [
          for (final clip in words.sentences[i]) clips[clip],
        ]),
    ],
    duration: _ms(timings.durationMs),
  );
}

ReaderSentence _sentence(BaseSentence base, SupportSentence support, SentenceTimings timing, List<AudioClip> clips) {
  final offsets = utf16Offsets(base.text);
  return ReaderSentence(
    index: base.index,
    text: base.text,
    translation: support.translation,
    note: support.note,
    startMs: timing.startMs,
    endMs: timing.endMs,
    tokens: [
      for (final (i, token) in base.tokens.indexed)
        ReaderToken(
          index: i,
          start: offsets[token.start],
          end: offsets[token.end],
          startMs: timing.tokens[i][1],
          endMs: timing.tokens[i][2],
          clip: clips[i],
          lemma: token.lemma,
          pos: token.pos.toJson(),
          lexemeKey: token.lexeme,
          gloss: support.tokens[i].gloss,
          note: support.tokens[i].note,
        ),
    ],
    chunks: [
      for (final (i, chunk) in base.chunks.indexed)
        ReaderChunk(
          startToken: chunk.startToken,
          endToken: chunk.endToken,
          kind: chunk.kind.toJson(),
          gloss: support.chunks[i].gloss,
          note: support.chunks[i].note,
        ),
    ],
  );
}

Duration _ms(int milliseconds) => Duration(milliseconds: milliseconds);

/// For each place in [text] counted in characters, as the published files do, the place that Dart counts.
List<int> utf16Offsets(String text) {
  final offsets = [0];
  for (final rune in text.runes) {
    offsets.add(offsets.last + (rune > 0xFFFF ? 2 : 1));
  }
  return offsets;
}
