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
        border: Border.all(color: colors.rule),
        borderRadius: BorderRadius.circular(Radii.chip),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.s2, vertical: 3),
        child: Text(code, style: AppText.levelCode.copyWith(color: colors.ink)),
      ),
    );
  }
}
