import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/features/preview/application/preview.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Puts a strip above [child] in the preview, so that nobody takes it for the app, with the way out of it.
class PreviewStrip extends ConsumerWidget {
  const PreviewStrip({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leave = ref.watch(leavePreviewProvider);
    if (leave == null) return child;
    final texts = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    return Column(
      children: [
        ColoredBox(
          color: colors.pen,
          child: SafeArea(
            bottom: false,
            child: ReadingColumn(
              child: Padding(
                padding: const EdgeInsets.only(left: Space.screen, right: Space.s2),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(texts.preview_title, style: AppText.label.copyWith(color: colors.onPen)),
                    ),
                    TextButton(
                      onPressed: leave,
                      style: TextButton.styleFrom(
                        foregroundColor: colors.onPen,
                        textStyle: AppText.label,
                        minimumSize: const Size(Space.tapTarget, Space.tapTarget),
                      ),
                      child: Text(texts.close),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: MediaQuery.removePadding(context: context, removeTop: true, child: child),
        ),
      ],
    );
  }
}
