import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/content/levels.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/progress/reader_profile.dart';
import 'package:litline/core/widgets/catalog_missing.dart';
import 'package:litline/core/widgets/write_down.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Lets the reader choose one of the levels that have stories.
Future<void> showLevelSheet(BuildContext context, WidgetRef ref) async {
  final chosen = await showAppSheet<String>(context, builder: (_) => const _LevelSheet());
  final level = ref.read(readerProfileProvider).level;
  if (chosen == null || chosen == level || !context.mounted) return;
  await writeDown(context, ref, LevelChanged(from: level ?? chosen, to: chosen, reason: LevelChangeReason.manual));
}

class _LevelSheet extends ConsumerWidget {
  const _LevelSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final current = ref.watch(readerProfileProvider.select((profile) => profile.level));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            AppLocalizations.of(context).level_title,
            style: AppText.sectionTitle.copyWith(color: colors.ink),
          ),
        ),
        ...switch (ref.watch(levelsProvider)) {
          AsyncValue(value: final levels?) => [
            for (final level in levels)
              Padding(
                padding: const EdgeInsets.only(top: Space.x3),
                child: SelectBox(
                  selected: level.code == current,
                  onPressed: () => Navigator.pop(context, level.code),
                  child: LevelText(
                    level,
                    below: Text(level.description, style: AppText.bodySmall.copyWith(color: colors.pencil)),
                  ),
                ),
              ),
          ],
          // Nothing to choose from: the sheet says why, as the welcome does.
          AsyncError() => const [SizedBox(height: Space.x3), CatalogMissing(unreadable: true, inSheet: true)],
          AsyncData() => const [SizedBox(height: Space.x3), CatalogMissing(inSheet: true)],
          // The phone answers before the eye would see a sign of waiting.
          _ => const [],
        },
      ],
    );
  }
}

/// The code and the name of a level, with something that explains it.
class LevelText extends StatelessWidget {
  const LevelText(this.level, {super.key, required this.below});

  final LevelRow level;
  final Widget below;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          LevelChip(code: level.code),
          const SizedBox(width: Space.x2),
          Expanded(
            child: Text(level.title, style: AppText.sectionTitle.copyWith(color: AppColors.of(context).ink)),
          ),
        ],
      ),
      const SizedBox(height: Space.x2),
      below,
    ],
  );
}
