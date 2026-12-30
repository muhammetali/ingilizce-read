import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:reader/reader.dart';

/// The word at [place] of a story as it goes into the review; null for a name of a person or a place.
MetWord? metWord(OpenStory opened, TokenRef place) {
  final sentence = opened.story.sentences[place.sentence];
  final token = sentence.tokens[place.token];
  final lexeme = token.lexemeKey;
  if (lexeme == null) return null;
  final general = opened.pack.support.lexemes[lexeme]?.gloss;
  final here = token.gloss ?? general ?? token.lemma;
  return MetWord(
    lexeme: lexeme,
    sentence: place.sentence,
    token: place.token,
    sentenceText: sentence.text,
    tokenStart: token.start,
    tokenEnd: token.end,
    contextGloss: here,
    lexemeGloss: general ?? here,
  );
}
