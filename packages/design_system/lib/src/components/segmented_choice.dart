import 'package:material_ui/material_ui.dart';

import 'package:design_system/src/colors.dart';
import 'package:design_system/src/metrics.dart';
import 'package:design_system/src/typography.dart';

/// A small set of mutually exclusive settings, such as speed.
class SegmentedChoice<T> extends StatelessWidget {
  const SegmentedChoice({super.key, required this.options, required this.value, required this.onChanged});

  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(Space.s1),
      decoration: BoxDecoration(color: colors.paperSunken, borderRadius: BorderRadius.circular(Radii.control)),
      child: Row(
        children: [
          for (final (option, text) in options)
            Expanded(
              child: Semantics(
                button: true,
                inMutuallyExclusiveGroup: true,
                selected: option == value,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(option),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: Space.tapTarget - Space.s2),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: option == value ? colors.paperRaised : null,
                      borderRadius: BorderRadius.circular(Radii.control - Space.s1),
                    ),
                    child: Text(
                      text,
                      textAlign: TextAlign.center,
                      style: AppText.label.copyWith(color: option == value ? colors.ink : colors.pencil),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
