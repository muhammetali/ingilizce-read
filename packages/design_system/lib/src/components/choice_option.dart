import 'package:design_system/src/colors.dart';
import 'package:design_system/src/components/learned_text.dart';
import 'package:design_system/src/metrics.dart';
import 'package:design_system/src/typography.dart';
import 'package:material_ui/material_ui.dart';

enum ChoiceState {
  /// Nothing is answered yet.
  open,
  correct,
  wrong,

  /// Answered, and this option was neither chosen nor right.
  other,
}

/// One answer of a question.
class ChoiceOption extends StatelessWidget {
  const ChoiceOption({
    super.key,
    required this.text,
    required this.onPressed,
    this.english = false,
    this.state = ChoiceState.open,
    this.stateLabel,
  }) : assert(
         stateLabel != null || state == ChoiceState.open || state == ChoiceState.other,
         'A screen reader has to say whether the answer is right.',
       );

  final String text;

  /// Null once the question is answered.
  final VoidCallback? onPressed;

  /// English is set in the reading typeface.
  final bool english;
  final ChoiceState state;
  final String? stateLabel;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final (icon, iconColor, frame) = switch (state) {
      ChoiceState.open => (Icons.circle_outlined, colors.pencil, colors.rule),
      ChoiceState.correct => (Icons.check_circle_rounded, colors.correct, colors.correct),
      ChoiceState.wrong => (Icons.cancel_rounded, colors.wrong, colors.wrong),
      ChoiceState.other => (Icons.circle_outlined, colors.rule, colors.rule),
    };
    final color = state == ChoiceState.other ? colors.pencil : colors.ink;
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        child: Material(
          type: MaterialType.transparency,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: frame, width: Strokes.thin),
            borderRadius: BorderRadius.circular(Radii.control),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Sizes.control),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.x4, vertical: Space.x3),
                child: Row(
                  children: [
                    Icon(icon, color: iconColor, semanticLabel: stateLabel),
                    const SizedBox(width: Space.x3),
                    Expanded(
                      child: english
                          ? LearnedText(text, style: AppText.bodyEnglish.copyWith(color: color))
                          : Text(text, style: AppText.body.copyWith(color: color)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
