import 'package:design_system/src/colors.dart';
import 'package:design_system/src/metrics.dart';
import 'package:material_ui/material_ui.dart';

/// One of several boxes of which exactly one can be chosen, such as a level.
class SelectBox extends StatelessWidget {
  const SelectBox({super.key, required this.selected, required this.onPressed, required this.child});

  final bool selected;
  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return MergeSemantics(
      child: Semantics(
        button: true,
        inMutuallyExclusiveGroup: true,
        selected: selected,
        child: Material(
          type: MaterialType.transparency,
          shape: RoundedRectangleBorder(
            side: selected
                ? BorderSide(color: colors.action, width: Strokes.thick)
                : BorderSide(color: colors.rule, width: Strokes.thin),
            borderRadius: BorderRadius.circular(Radii.control),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Sizes.control),
              child: Padding(
                padding: const EdgeInsets.all(Space.x4),
                child: Row(
                  children: [
                    // The empty circle keeps the place of the tick, so that nothing moves.
                    Icon(
                      selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                      color: selected ? colors.action : colors.rule,
                    ),
                    const SizedBox(width: Space.x3),
                    Expanded(child: child),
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
