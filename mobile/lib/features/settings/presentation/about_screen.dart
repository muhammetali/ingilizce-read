import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/app_version.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Which app this is, how its stories are made, and whose work is in it.
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final version = switch (ref.watch(appVersionProvider).value) {
      null => null,
      (:final name, :final build) => texts.about_version(name, build),
    };
    return Scaffold(
      body: TitledPage(
        title: texts.about_title,
        back: BackArrow(label: texts.back, onPressed: onBack),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.screen, Space.s6, Space.screen, Space.s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Wordmark(),
                if (version != null) ...[
                  const SizedBox(height: Space.s3),
                  Text(version, style: AppText.body.copyWith(color: colors.pencil)),
                ],
                const SizedBox(height: Space.s6),
                Text(texts.about_stories, style: AppText.body.copyWith(color: colors.ink)),
              ],
            ),
          ),
          SettingTile(
            title: texts.about_licenses,
            onPressed: () =>
                showLicensePage(context: context, applicationName: Wordmark.name, applicationVersion: version),
          ),
          const Divider(indent: Space.screen, endIndent: Space.screen),
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.screen, Space.s6, Space.screen, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(texts.about_credits, style: AppText.sectionTitle.copyWith(color: colors.ink)),
                ),
                const SizedBox(height: Space.s2),
                Text(texts.about_credits_fonts, style: AppText.body.copyWith(color: colors.pencil)),
                const SizedBox(height: Space.s2),
                Text(texts.about_credits_voices, style: AppText.body.copyWith(color: colors.pencil)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
