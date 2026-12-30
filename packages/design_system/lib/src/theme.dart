import 'package:material_ui/material_ui.dart';

import 'package:design_system/src/colors.dart';
import 'package:design_system/src/metrics.dart';
import 'package:design_system/src/typography.dart';

ThemeData buildAppTheme(AppColors colors) {
  final scheme = ColorScheme(
    brightness: colors.brightness,
    primary: colors.pen,
    onPrimary: colors.onPen,
    secondary: colors.pen,
    onSecondary: colors.onPen,
    surface: colors.paper,
    onSurface: colors.ink,
    error: colors.wrong,
    onError: colors.paper,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: colors.paper,
    fontFamily: AppFonts.ui,
    package: AppFonts.package,
    extensions: [colors],
    textTheme: TextTheme(
      bodyMedium: AppText.body.copyWith(color: colors.ink),
      bodyLarge: AppText.body.copyWith(color: colors.ink),
      labelLarge: AppText.label.copyWith(color: colors.ink),
    ),
    dividerTheme: DividerThemeData(color: colors.rule, thickness: 0, space: 0),
    navigationBarTheme: NavigationBarThemeData(
      // It lies in a BottomBar, which has one.
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: Space.listRow,
      // No coloured mark behind the icon: the open tab is black and bold.
      indicatorColor: Colors.transparent,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(color: states.contains(WidgetState.selected) ? colors.ink : colors.pencil),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppText.tabSelected.copyWith(color: colors.ink)
            : AppText.caption.copyWith(color: colors.pencil),
      ),
    ),
    // Paper does not ripple: what is pressed gets a little darker.
    splashFactory: NoSplash.splashFactory,
    highlightColor: colors.ink.withValues(alpha: 0.08),
    focusColor: colors.ink.withValues(alpha: 0.08),
    hoverColor: colors.ink.withValues(alpha: 0.04),
    sliderTheme: SliderThemeData(
      activeTrackColor: colors.pen,
      inactiveTrackColor: colors.paperSunken,
      thumbColor: colors.pen,
    ),
  );
}
