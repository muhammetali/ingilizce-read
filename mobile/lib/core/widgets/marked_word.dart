import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// A sentence with the word in it that is asked for.
class MarkedWord extends ConsumerWidget {
  const MarkedWord(this.word, {super.key});

  final MetWord word;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Semantics(
    // The mark cannot be heard.
    attributedLabel:
        learnedLabel(context, word.sentenceText, around: (sentence) => '$sentence ') +
        learnedLabel(context, word.word, around: AppLocalizations.of(context).marked_word),
    excludeSemantics: true,
    child: MarkerStroke(
      text: word.sentenceText,
      style: AppText.question.copyWith(color: AppColors.of(context).ink),
      marker: ref.watch(preferencesProvider.select((preferences) => preferences.marker)),
      range: TextRange(start: word.tokenStart, end: word.tokenEnd),
    ),
  );
}
