import 'package:design_system/src/colors.dart';
import 'package:design_system/src/typography.dart';
import 'package:material_ui/material_ui.dart';

/// A number that matters, with what it counts beside it: the number in the typeface of the stories, the word in the one
/// of the interface.
class Figure extends StatelessWidget {
  const Figure(this.number, {super.key, required this.unit}) : _isLarge = true;

  const Figure.small(this.number, {super.key, required this.unit}) : _isLarge = false;

  final String number;
  final String unit;
  final bool _isLarge;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Text.rich(
      TextSpan(
        style: AppText.body.copyWith(color: colors.pencil),
        children: [
          TextSpan(
            text: number,
            style: (_isLarge ? AppText.numeral : AppText.numeralSmall).copyWith(color: colors.ink),
          ),
          TextSpan(text: ' $unit'),
        ],
      ),
    );
  }
}
