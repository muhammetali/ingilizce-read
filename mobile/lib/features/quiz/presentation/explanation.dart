import 'package:design_system/design_system.dart';
import 'package:litline/features/quiz/application/quiz_items.dart';
import 'package:material_ui/material_ui.dart';

/// Why the answer is right: what the story says, and what that means in the reader's language.
class Explanation extends StatelessWidget {
  const Explanation(this.item, {super.key, required this.withSentence});

  final QuizItem item;
  final bool withSentence;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final meaning = switch (item) {
      StoryQuestion(:final explanation) => explanation,
      WordQuestion(:final sentence) || ListeningQuestion(:final sentence) => sentence.translation,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (withSentence) LearnedText(item.sentence.text, style: AppText.bodyEnglish.copyWith(color: colors.ink)),
        if (withSentence && meaning != null) const SizedBox(height: Space.beforeTranslation),
        if (meaning != null) Text(meaning, style: AppText.body.copyWith(color: colors.pen)),
      ],
    );
  }
}
