import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/progress/review_scheduler.dart';
import 'package:litline/features/review/application/review_words.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The words of the reader and how well they are known.
class ReviewScreen extends ConsumerWidget {
  const ReviewScreen({super.key, required this.onLibrary});

  final VoidCallback onLibrary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    return TitledPage(
      title: texts.review_title,
      children: [
        const SizedBox(height: Space.s7),
        ...switch (ref.watch(wordGroupsProvider)) {
          AsyncData(:final value) when value.isEmpty => [
            StateMessage(
              title: texts.review_empty_title,
              body: texts.review_empty_body,
              actionLabel: texts.review_to_library,
              onAction: onLibrary,
            ),
          ],
          AsyncData(:final value) => [_Groups(value)],
          AsyncError() => [StateMessage(title: texts.review_failed_title, body: texts.catalog_unreadable_body)],
          // The phone answers before the eye would see a sign of waiting.
          AsyncLoading() => const [],
        },
      ],
    );
  }
}

class _Groups extends StatelessWidget {
  const _Groups(this.counts);

  final Map<WordGroup, int> counts;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.screen),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(texts.review_words, style: AppText.sectionTitle.copyWith(color: colors.ink)),
          ),
          for (final group in WordGroup.values)
            Padding(
              padding: const EdgeInsets.only(top: Space.s3),
              child: MergeSemantics(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(texts.review_group(group.name), style: AppText.body.copyWith(color: colors.pencil)),
                    ),
                    const SizedBox(width: Space.s4),
                    Text('${counts[group] ?? 0}', style: AppText.body.copyWith(color: colors.ink)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
