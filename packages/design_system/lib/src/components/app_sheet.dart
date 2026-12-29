import 'package:design_system/src/colors.dart';
import 'package:design_system/src/metrics.dart';
import 'package:material_ui/material_ui.dart';

/// The bottom sheet used everywhere: raised paper, a grip, and a dimmed page.
Future<T?> showAppSheet<T>(BuildContext context, {required WidgetBuilder builder}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: AppColors.of(context).scrim,
    builder: (context) => _SheetPaper(builder: builder),
  );
}

/// Reads the colours while showing, so a theme picked in the sheet applies to it.
class _SheetPaper extends StatelessWidget {
  const _SheetPaper({required this.builder});

  final WidgetBuilder builder;

  static const _corners = BorderRadius.vertical(top: Radius.circular(Radii.sheet));

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    // The padding is what is left of the safe area once the keyboard is up.
    final below = MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom;
    return DecoratedBox(
      decoration: floatingPaper(colors, _corners),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: _corners,
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Outside the scrolling part, so that a long sheet can still be pulled down.
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(top: Space.s2, bottom: Space.s4),
                decoration: BoxDecoration(color: colors.rule, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(Space.screen, 0, Space.screen, Space.s6 + below),
                child: builder(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
