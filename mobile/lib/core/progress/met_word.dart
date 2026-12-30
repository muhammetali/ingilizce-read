import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/database/database.dart';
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

extension RememberedWord on LexemeStateRow {
  /// The word as it was met first.
  MetWord get met => MetWord(
    lexeme: lexeme,
    sentence: sentenceIndex,
    token: tokenIndex,
    sentenceText: sentenceText,
    tokenStart: tokenStart,
    tokenEnd: tokenEnd,
    contextGloss: contextGloss,
    lexemeGloss: lexemeGloss,
  );
}

/// The parts of the key that the published files give to a word of the dictionary: "get|VERB".
({String lemma, String pos}) lexemeParts(String lexeme) {
  final cut = lexeme.lastIndexOf('|');
  return (lemma: lexeme.substring(0, cut), pos: lexeme.substring(cut + 1));
}
