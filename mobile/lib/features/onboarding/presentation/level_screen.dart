import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/content/levels.dart';
import 'package:litline/core/widgets/catalog_missing.dart';
import 'package:litline/core/widgets/level_sheet.dart';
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
                  child: LevelText(
                    row,
                    below: LearnedText(
                      row.sample,
                      style: AppText.bodyEnglish.copyWith(color: AppColors.of(context).ink),
                    ),
                  ),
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
