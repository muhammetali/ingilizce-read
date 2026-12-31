import 'package:design_system/src/colors.dart';
import 'package:design_system/src/metrics.dart';
import 'package:design_system/src/typography.dart';
import 'package:material_ui/material_ui.dart';

/// The code of a level, such as A1.
class LevelChip extends StatelessWidget {
  const LevelChip({super.key, required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: colors.rule, width: Strokes.thin),
        borderRadius: BorderRadius.circular(Radii.chip),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Sizes.chip),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.x2),
          // As wide as its code, which stands in the middle of the height.
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [Text(code, style: AppText.levelCode.copyWith(color: colors.ink))],
          ),
        ),
      ),
    );
  }
}
