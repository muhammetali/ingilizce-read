import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/content/catalog_sync.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// What a screen shows instead of the catalog as long as the phone has none: that it is on its way, or why it is not.
class CatalogMissing extends ConsumerWidget {
  const CatalogMissing({super.key, this.unreadable = false});

  /// The database of the phone cannot be read; the server is no help then.
  final bool unreadable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    if (unreadable) return StateMessage(title: texts.catalog_failed_title, body: texts.catalog_unreadable_body);
    final sync = ref.watch(catalogSyncProvider);
    // There is only something to say when the search has ended.
    if (sync.isLoading) return Center(child: CircularProgressIndicator(semanticsLabel: texts.catalog_loading));
    if (sync.value is UnsupportedSchemaFailure) {
      return StateMessage(title: texts.catalog_failed_title, body: texts.catalog_update_app);
    }
    return StateMessage(
      title: texts.catalog_failed_title,
      body: sync.value is StorageFailure ? texts.catalog_failed_full : texts.catalog_failed_body,
      actionLabel: texts.try_again,
      onAction: ref.read(catalogSyncProvider.notifier).again,
    );
  }
}
