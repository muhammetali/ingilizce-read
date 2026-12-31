import 'package:design_system/src/colors.dart';
import 'package:design_system/src/layout.dart';
import 'package:design_system/src/metrics.dart';
import 'package:design_system/src/typography.dart';
import 'package:material_ui/material_ui.dart';

/// Says something short at the bottom of the page for three seconds. A new one replaces the old one.
void showAppToast(BuildContext context, String message) {
  final colors = AppColors.of(context);
  final layout = PageLayout.of(context);
  // The page may have the tabs at its side; the message belongs to the column of the page.
  final before = layout.windowWidth - layout.pageWidth + layout.marginStart + Space.x4;
  final after = layout.marginEnd + Space.x4;
  ScaffoldMessenger.of(context)
    ..removeCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message, style: AppText.bodySmall.copyWith(color: colors.paper)),
        backgroundColor: colors.ink,
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsetsDirectional.fromSTEB(before, 0, after, Space.x4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.control)),
        elevation: 0,
        duration: Motion.toast,
      ),
    );
}
