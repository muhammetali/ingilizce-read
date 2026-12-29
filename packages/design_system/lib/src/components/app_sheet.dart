import 'package:material_ui/material_ui.dart';

import '../colors.dart';
import '../metrics.dart';

/// The bottom sheet used everywhere: raised paper, a grip, and a dimmed page.
Future<T?> showAppSheet<T>(BuildContext context, {required WidgetBuilder builder}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: AppColors.of(context).scrim,
    builder: (context) => _SheetPaper(builder: builder),
  );
}

/// Reads the colours while showing, so a theme picked in the sheet applies to it.
class _SheetPaper extends StatelessWidget {
  const _SheetPaper({required this.builder});

  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Material(
      color: colors.paperRaised,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.sheet))),
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          left: Space.screen,
          right: Space.screen,
          top: Space.s2,
          bottom: Space.s6 + MediaQuery.viewPaddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: Space.s4),
                decoration: BoxDecoration(color: colors.rule, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            builder(context),
          ],
        ),
      ),
    );
  }
}
