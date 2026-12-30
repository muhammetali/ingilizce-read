import 'package:design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

/// Something in the language being learned and, below it, what it means. Either can be missing.
class Meaning extends StatelessWidget {
  const Meaning({super.key, this.learned, this.meaning});

  final String? learned;
  final String? meaning;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (learned case final learned?) LearnedText(learned, style: AppText.bodyEnglish.copyWith(color: colors.ink)),
        if (learned != null && meaning != null) const SizedBox(height: Space.beforeTranslation),
        if (meaning case final meaning?) Text(meaning, style: AppText.body.copyWith(color: colors.pen)),
      ],
    );
  }
}
