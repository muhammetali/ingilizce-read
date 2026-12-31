import 'package:design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

/// An English word and what it means.
typedef WordMeaning = ({String word, String gloss});

/// Words under a title, each beside its meaning.
class WordList extends StatelessWidget {
  const WordList({super.key, required this.title, required this.words});

  final String title;
  final List<WordMeaning> words;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: AppText.sectionTitle.copyWith(color: colors.ink)),
        ),
        for (final (:word, :gloss) in words)
          Padding(
            padding: const EdgeInsets.only(top: Space.x3),
            child: MergeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: LearnedText(word, style: AppText.bodyEnglish.copyWith(color: colors.ink)),
                  ),
                  const SizedBox(width: Space.x4),
                  Expanded(
                    child: Text(gloss, style: AppText.body.copyWith(color: colors.pen)),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
