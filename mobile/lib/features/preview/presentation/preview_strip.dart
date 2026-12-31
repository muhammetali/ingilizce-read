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
          color: colors.action,
          child: SafeArea(
            bottom: false,
            child: ReadingColumn(
              child: Padding(
                padding: EdgeInsetsDirectional.only(start: context.gutter, end: Space.x2),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(texts.preview_title, style: AppText.label.copyWith(color: colors.onAction)),
                    ),
                    TextButton(
                      onPressed: leave,
                      style: TextButton.styleFrom(
                        foregroundColor: colors.onAction,
                        textStyle: AppText.label,
                        minimumSize: const Size(Sizes.tapTarget, Sizes.tapTarget),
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
