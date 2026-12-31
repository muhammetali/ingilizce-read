import 'package:material_ui/material_ui.dart';

import 'package:design_system/src/colors.dart';
import 'package:design_system/src/metrics.dart';
import 'package:design_system/src/typography.dart';

ThemeData buildAppTheme(AppColors colors) {
  final scheme = ColorScheme(
    brightness: colors.brightness,
    primary: colors.action,
    onPrimary: colors.onAction,
    secondary: colors.pen,
    onSecondary: colors.onAction,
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
    dividerTheme: DividerThemeData(color: colors.rule, thickness: Strokes.hairline, space: Strokes.hairline),
    navigationBarTheme: NavigationBarThemeData(
      // It lies in a BottomBar, which has one.
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: Sizes.listRow,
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
    highlightColor: colors.pressedInk,
    focusColor: colors.focusedInk,
    hoverColor: colors.hoveredInk,
    navigationRailTheme: NavigationRailThemeData(
      // It lies in a TabFrame, which has one.
      backgroundColor: Colors.transparent,
      elevation: 0,
      minWidth: Sizes.rail,
      groupAlignment: -1,
      labelType: NavigationRailLabelType.all,
      // The open tab looks as it does in the bar at the bottom.
      useIndicator: false,
      selectedIconTheme: IconThemeData(color: colors.ink, size: Sizes.icon),
      unselectedIconTheme: IconThemeData(color: colors.pencil, size: Sizes.icon),
      selectedLabelTextStyle: AppText.tabSelected.copyWith(color: colors.ink),
      unselectedLabelTextStyle: AppText.caption.copyWith(color: colors.pencil),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: colors.action,
      inactiveTrackColor: colors.paperSunken,
      thumbColor: colors.action,
    ),
  );
}
