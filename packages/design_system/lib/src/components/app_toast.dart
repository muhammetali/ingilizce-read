import 'package:design_system/src/colors.dart';
import 'package:design_system/src/components/reading_column.dart';
import 'package:design_system/src/metrics.dart';
import 'package:design_system/src/typography.dart';
import 'package:material_ui/material_ui.dart';

/// Says something short at the bottom of the page for three seconds. A new one replaces the old one.
void showAppToast(BuildContext context, String message) {
  final colors = AppColors.of(context);
  final side = ReadingColumn.marginIn(MediaQuery.sizeOf(context).width) + Space.s4;
  ScaffoldMessenger.of(context)
    ..removeCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message, style: AppText.bodySmall.copyWith(color: colors.paper)),
        backgroundColor: colors.ink,
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.fromLTRB(side, 0, side, Space.s4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.control)),
        elevation: 0,
        duration: const Duration(seconds: 3),
      ),
    );
}
