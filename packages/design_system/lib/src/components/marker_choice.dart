import 'package:design_system/src/colors.dart';
import 'package:design_system/src/metrics.dart';
import 'package:material_ui/material_ui.dart';

/// The colours of the marker as they look on this paper, one of them chosen.
class MarkerChoice extends StatelessWidget {
  const MarkerChoice({super.key, required this.value, required this.nameOf, required this.onChanged});

  final MarkerColor value;

  /// What a screen reader says for a colour.
  final String Function(MarkerColor marker) nameOf;
  final ValueChanged<MarkerColor> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final marker in MarkerColor.values)
          Semantics(
            button: true,
            inMutuallyExclusiveGroup: true,
            selected: marker == value,
            label: nameOf(marker),
            child: InkResponse(
              onTap: () => onChanged(marker),
              child: Container(
                width: Sizes.tapTarget,
                height: Sizes.tapTarget,
                decoration: BoxDecoration(
                  color: colors.markerFill(marker),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: marker == value ? colors.ink : colors.rule,
                    width: marker == value ? Strokes.thick : Strokes.thin,
                  ),
                ),
                child: marker == value ? Icon(Icons.check_rounded, color: colors.ink) : null,
              ),
            ),
          ),
      ],
    );
  }
}
