import 'package:litline/core/widgets/meaning.dart';
import 'package:litline/features/quiz/application/quiz_items.dart';
import 'package:material_ui/material_ui.dart';

/// Why the answer is right: what the story says, and what that means in the reader's language.
class Explanation extends StatelessWidget {
  const Explanation(this.item, {super.key, required this.withSentence});

  final QuizItem item;
  final bool withSentence;

  @override
  Widget build(BuildContext context) => Meaning(
    learned: withSentence ? item.sentence.text : null,
    meaning: switch (item) {
      StoryQuestion(:final explanation) => explanation,
      WordQuestion(:final sentence) || ListeningQuestion(:final sentence) => sentence.translation,
    },
  );
}
