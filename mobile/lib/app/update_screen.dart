import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/device/web_pages.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// All that a version shows which the server does not serve any more. There is no way past it, and one way out: the
/// page of our site that leads to the shops. The shops are not named here, because nobody can correct this version
/// any more; what that page says can be changed.
class UpdateScreen extends ConsumerWidget {
  const UpdateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: ReadingColumn(
          child: StateMessage(
            title: texts.update_title,
            body: texts.update_body,
            actionLabel: texts.update_action,
            onAction: () => _openUpdatePage(context, ref),
          ),
        ),
      ),
    );
  }

  Future<void> _openUpdatePage(BuildContext context, WidgetRef ref) async {
    final texts = AppLocalizations.of(context);
    final page = ref.read(envProvider).siteBase.resolve(texts.update_page);
    final isOpen = await ref.read(openWebPageProvider)(page);
    if (!isOpen && context.mounted) showAppToast(context, texts.page_failed('${page.authority}${page.path}'));
  }
}
