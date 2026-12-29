import 'package:reader/reader.dart';

/// Turns the three files of a story pack into the reader's models.
///
/// Offsets in the pack count Unicode code points; Dart strings count UTF-16
/// code units, so they are converted here.
ReaderStory readStory({
  required Map<String, Object?> base,
  required Map<String, Object?> support,
  required Map<String, Object?> timings,
}) {
  if (support['base_hash'] != timings['base_hash']) {
    throw const FormatException('translation and timings belong to different story versions');
  }
  final sentences = _maps(base['sentences']);
  final supported = _maps(support['sentences']);
  final timed = _maps(timings['sentences']);
  if (supported.length != sentences.length || timed.length != sentences.length) {
    throw const FormatException('pack layers have different sentence counts');
  }
  return ReaderStory(
    title: base['title']! as String,
    supportTitle: support['title'] as String?,
    paragraphs: [
      for (final paragraph in base['paragraphs']! as List<Object?>) (paragraph! as List<Object?>).cast<int>(),
    ],
    sentences: [for (var i = 0; i < sentences.length; i++) _sentence(sentences[i], supported[i], timed[i])],
    duration: Duration(milliseconds: timings['duration_ms']! as int),
  );
}

ReaderSentence _sentence(Map<String, Object?> base, Map<String, Object?> support, Map<String, Object?> timing) {
  final text = base['text']! as String;
  final offsets = _utf16Offsets(text);
  final tokens = _maps(base['tokens']);
  final glosses = _maps(support['tokens']);
  final times = [for (final time in timing['tokens']! as List<Object?>) (time! as List<Object?>).cast<int>()];
  final chunkGlosses = _maps(support['chunks']);
  final chunks = _maps(base['chunks']);
  return ReaderSentence(
    index: base['index']! as int,
    text: text,
    translation: support['translation'] as String?,
    note: support['note'] as String?,
    startMs: timing['start_ms']! as int,
    endMs: timing['end_ms']! as int,
    tokens: [
      for (var i = 0; i < tokens.length; i++)
        ReaderToken(
          index: i,
          start: offsets[tokens[i]['start']! as int],
          end: offsets[tokens[i]['end']! as int],
          startMs: times[i][1],
          endMs: times[i][2],
          lemma: tokens[i]['lemma']! as String,
          pos: tokens[i]['pos']! as String,
          lexemeKey: tokens[i]['lexeme'] as String?,
          gloss: glosses[i]['gloss'] as String?,
          note: glosses[i]['note'] as String?,
        ),
    ],
    chunks: [
      for (var i = 0; i < chunks.length; i++)
        ReaderChunk(
          startToken: chunks[i]['start_token']! as int,
          endToken: chunks[i]['end_token']! as int,
          kind: chunks[i]['kind']! as String,
          gloss: chunkGlosses[i]['gloss']! as String,
          note: chunkGlosses[i]['note'] as String?,
        ),
    ],
  );
}

List<Map<String, Object?>> _maps(Object? list) => (list! as List<Object?>).cast<Map<String, Object?>>();

/// For each code point offset of [text], the matching UTF-16 offset.
List<int> _utf16Offsets(String text) {
  final offsets = [0];
  for (final rune in text.runes) {
    offsets.add(offsets.last + (rune > 0xFFFF ? 2 : 1));
  }
  return offsets;
}
