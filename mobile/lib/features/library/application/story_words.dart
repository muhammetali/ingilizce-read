import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/core/widgets/word_list.dart';

/// The words that a story brings into the course, as they stand in a dictionary, with their meanings. Fetches the
/// story when it is not on the phone. Its error is a [Failure].
final storyWordsProvider = FutureProvider.autoDispose.family<List<WordMeaning>, String>((ref, storyId) async {
  final opened = await ref.watch(storyOpenerProvider).open(storyId, wantedVoice: ref.read(preferencesProvider).voice);
  final pack = opened.pack;
  final lemmas = {
    for (final sentence in pack.base.sentences)
      for (final token in sentence.tokens) token.lexeme: token.lemma,
  };
  return [
    for (final lexeme in opened.row.newLexemes)
      if ((lemmas[lexeme], pack.support.lexemes[lexeme]) case (final lemma?, final help?))
        (word: lemma, gloss: help.gloss),
  ];
}, retry: (_, _) => null);
