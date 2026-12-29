import 'package:material_ui/material_ui.dart';

import 'colors.dart';
import 'typography.dart';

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
    sliderTheme: SliderThemeData(
      activeTrackColor: colors.pen,
      inactiveTrackColor: colors.paperSunken,
      thumbColor: colors.pen,
    ),
  );
}
