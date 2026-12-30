import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/content/levels.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/widgets/catalog_missing.dart';
import 'package:litline/features/onboarding/presentation/onboarding_page.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The second step: a reader knows their level best from a text that is easy to read.
class LevelScreen extends ConsumerStatefulWidget {
  const LevelScreen({super.key, required this.onContinue});

  final void Function(String level) onContinue;

  @override
  ConsumerState<LevelScreen> createState() => _LevelScreenState();
}

class _LevelScreenState extends ConsumerState<LevelScreen> {
  String? _level;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final levels = ref.watch(levelsProvider);
    final level = _level;
    return OnboardingPage(
      step: 2,
      button: AppButton(
        label: texts.onboarding_level_action,
        onPressed: level == null ? null : () => widget.onContinue(level),
      ),
      children: [
        OnboardingQuestion(title: texts.onboarding_level_title, body: texts.onboarding_level_body),
        ...switch (levels) {
          AsyncData(value: final rows?) => [
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: Space.s3),
                child: SelectBox(
                  selected: row.code == level,
                  onPressed: () => setState(() => _level = row.code),
                  child: _Level(row),
                ),
              ),
          ],
          AsyncError() => const [CatalogMissing(unreadable: true)],
          _ => const [CatalogMissing()],
        },
      ],
    );
  }
}

class _Level extends StatelessWidget {
  const _Level(this.level);

  final LevelRow level;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            LevelChip(code: level.code),
            const SizedBox(width: Space.s2),
            Expanded(
              child: Text(level.title, style: AppText.sectionTitle.copyWith(color: colors.ink)),
            ),
          ],
        ),
        const SizedBox(height: Space.s2),
        Text(level.sample, style: AppText.bodyEnglish.copyWith(color: colors.ink)),
      ],
    );
  }
}
