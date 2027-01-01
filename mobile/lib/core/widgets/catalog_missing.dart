import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/content/catalog_sync.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// What a screen shows instead of the catalog as long as the phone has none: that it is on its way, or why it is not.
class CatalogMissing extends ConsumerWidget {
  const CatalogMissing({super.key, this.unreadable = false, this.inSheet = false});

  /// The database of the phone cannot be read; the server is no help then.
  final bool unreadable;

  /// Under the title of a sheet, which has margins of its own, and not in the place of a page.
  final bool inSheet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    final sync = ref.watch(catalogSyncProvider);
    // There is only something to say when the search has ended.
    if (!unreadable && sync.isLoading) {
      return Center(child: CircularProgressIndicator(semanticsLabel: texts.catalog_loading));
    }
    final title = texts.catalog_failed_title;
    final canAsk = !unreadable && sync.value is! UnsupportedSchemaFailure;
    final body = switch (sync.value) {
      _ when unreadable => texts.catalog_unreadable_body,
      UnsupportedSchemaFailure() => texts.catalog_update_app,
      StorageFailure() => texts.catalog_failed_full,
      _ => texts.catalog_failed_body,
    };
    final again = canAsk ? ref.read(catalogSyncProvider.notifier).again : null;
    if (!inSheet) {
      return StateMessage(title: title, body: body, actionLabel: canAsk ? texts.try_again : null, onAction: again);
    }
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppText.body.copyWith(color: colors.ink)),
        const SizedBox(height: Space.x1),
        Text(body, style: AppText.body.copyWith(color: colors.pencil)),
        if (again != null) ...[
          const SizedBox(height: Space.x4),
          AppButton(label: texts.try_again, kind: AppButtonKind.secondary, onPressed: again),
        ],
      ],
    );
  }
}
