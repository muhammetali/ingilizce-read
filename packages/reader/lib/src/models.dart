import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// The reader's own small models. The app converts packs into these.
@immutable
class ReaderStory {
  const ReaderStory({
    required this.title,
    required this.paragraphs,
    required this.sentences,
    required this.duration,
    this.supportTitle,
  });

  final String title;
  final String? supportTitle;

  /// Sentence indexes, paragraph by paragraph.
  final List<List<int>> paragraphs;
  final List<ReaderSentence> sentences;
  final Duration duration;

  /// Where a sentence lies in the narration, with a little of the silence around it.
  AudioClip clipOf(int sentence) {
    final ReaderSentence(:startMs, :endMs) = sentences[sentence];
    return AudioClip(
      from: Duration(milliseconds: math.max(0, startMs - _silenceBeforeMs)),
      to: Duration(milliseconds: math.min(duration.inMilliseconds, endMs + _silenceAfterMs)),
    );
  }

  static const _silenceBeforeMs = 40;
  static const _silenceAfterMs = 60;
}

@immutable
class ReaderSentence {
  const ReaderSentence({
    required this.index,
    required this.text,
    required this.tokens,
    required this.startMs,
    required this.endMs,
    this.chunks = const [],
    this.translation,
    this.note,
  });

  final int index;
  final String text;
  final String? translation;
  final String? note;

  /// Sorted by [ReaderToken.start]; position in the list equals the index.
  final List<ReaderToken> tokens;
  final List<ReaderChunk> chunks;
  final int startMs;
  final int endMs;

  ReaderChunk? chunkOf(int token) {
    for (final chunk in chunks) {
      if (token >= chunk.startToken && token <= chunk.endToken) return chunk;
    }
    return null;
  }
}

/// A stretch of an audio file that starts and ends in silence.
@immutable
class AudioClip {
  const AudioClip({required this.from, required this.to});

  final Duration from;
  final Duration to;

  @override
  bool operator ==(Object other) => other is AudioClip && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);

  @override
  String toString() => 'AudioClip($from, $to)';
}

@immutable
class ReaderToken {
  const ReaderToken({
    required this.index,
    required this.start,
    required this.end,
    required this.startMs,
    required this.endMs,
    required this.clip,
    required this.lemma,
    required this.pos,
    this.gloss,
    this.note,
    this.lexemeKey,
  });

  final int index;

  /// Offsets into the sentence text in UTF-16 code units, end exclusive.
  final int start;
  final int end;
  final int startMs;
  final int endMs;

  /// The word spoken on its own, in the file with the word recordings.
  final AudioClip clip;
  final String lemma;
  final String pos;
  final String? gloss;
  final String? note;
  final String? lexemeKey;
}

/// Several words that carry one meaning, such as "get on".
@immutable
class ReaderChunk {
  const ReaderChunk({
    required this.startToken,
    required this.endToken,
    required this.kind,
    required this.gloss,
    this.note,
  });

  final int startToken;

  /// Inclusive.
  final int endToken;
  final String kind;
  final String gloss;
  final String? note;
}

@immutable
class TokenRef {
  const TokenRef(this.sentence, this.token);

  final int sentence;
  final int token;

  @override
  bool operator ==(Object other) => other is TokenRef && other.sentence == sentence && other.token == token;

  @override
  int get hashCode => Object.hash(sentence, token);

  @override
  String toString() => 'TokenRef($sentence, $token)';
}
