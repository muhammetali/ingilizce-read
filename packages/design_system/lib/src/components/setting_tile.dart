import 'package:design_system/src/colors.dart';
import 'package:design_system/src/layout.dart';
import 'package:design_system/src/metrics.dart';
import 'package:design_system/src/typography.dart';
import 'package:material_ui/material_ui.dart';

/// A line of a list of settings: what it is, and at its end how it is set. It opens where that can be changed.
class SettingTile extends StatelessWidget {
  const SettingTile({super.key, required this.title, this.value, required this.onPressed});

  final String title;
  final String? value;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Sizes.listRow),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: context.gutter, vertical: Space.x2),
              child: Row(
                children: [
                  Expanded(
                    // With large letters the value goes below the title.
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: Space.x4,
                      children: [
                        Text(title, style: AppText.body.copyWith(color: colors.ink)),
                        if (value case final value?) Text(value, style: AppText.body.copyWith(color: colors.pencil)),
                      ],
                    ),
                  ),
                  const SizedBox(width: Space.x2),
                  Icon(Icons.chevron_right_rounded, color: colors.pencil),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
