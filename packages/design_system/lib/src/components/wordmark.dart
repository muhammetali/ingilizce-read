import 'package:material_ui/material_ui.dart';

import 'package:design_system/src/colors.dart';

/// The name with its highlighter stroke, the same drawing as on the launch screen.
///
/// The images come from tools/brand/make.sh.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key});

  @override
  Widget build(BuildContext context) {
    final night = AppColors.of(context).brightness == Brightness.dark;
    return Image.asset(
      night ? 'assets/brand/wordmark_night.png' : 'assets/brand/wordmark.png',
      package: 'design_system',
      semanticLabel: 'Litline',
    );
  }
}
