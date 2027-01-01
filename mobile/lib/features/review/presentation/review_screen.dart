import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/progress/review_scheduler.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/features/review/application/review_words.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// How many words wait today, and how well the reader knows all of them.
class ReviewScreen extends ConsumerWidget {
  const ReviewScreen({super.key, required this.onLibrary, required this.onStart});

  final VoidCallback onLibrary;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    return TitledPage(
      title: texts.review_title,
      wide: true,
      children: [
        const SizedBox(height: Space.x8),
        ...switch (ref.watch(reviewProvider)) {
          AsyncData(value: Review(words: [])) => [
            Facing(
              first: StateMessage(
                title: texts.review_empty_title,
                body: texts.review_empty_body,
                actionLabel: texts.review_to_library,
                onAction: onLibrary,
              ),
            ),
          ],
          AsyncData(:final value) => [
            Facing(
              gap: Space.x10,
              first: _Part(
                value.today.isEmpty
                    ? _Done(tomorrow: value.tomorrow)
                    : _Waiting(count: value.today.length, onStart: onStart),
              ),
              second: _Part(
                _Groups(value.groups, marker: ref.watch(preferencesProvider.select((choices) => choices.marker))),
              ),
            ),
          ],
          AsyncError() => [
            Facing(
              first: StateMessage(
                title: texts.review_failed_title,
                body: texts.catalog_unreadable_body,
                actionLabel: texts.try_again,
                onAction: () => readWordsAgain(ref),
              ),
            ),
          ],
          // The phone answers before the eye would see a sign of waiting.
          AsyncLoading() => const [],
        },
      ],
    );
  }
}

/// One of the two parts of the page, between the edges of its column.
class _Part extends StatelessWidget {
  const _Part(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: context.gutter),
    child: child,
  );
}

class _Waiting extends StatelessWidget {
  const _Waiting({required this.count, required this.onStart});

  final int count;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('$count', style: AppText.numeral.copyWith(color: colors.ink)),
              Text(texts.review_waiting, style: AppText.body.copyWith(color: colors.pencil)),
            ],
          ),
        ),
        const SizedBox(height: Space.x5),
        AppButton(label: texts.review_start, onPressed: onStart),
      ],
    );
  }
}

class _Done extends StatelessWidget {
  const _Done({required this.tomorrow});

  final int tomorrow;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(texts.review_done, style: AppText.sectionTitle.copyWith(color: colors.ink)),
          if (tomorrow > 0) ...[
            const SizedBox(height: Space.x1),
            Text(texts.review_tomorrow(tomorrow), style: AppText.body.copyWith(color: colors.pencil)),
          ],
        ],
      ),
    );
  }
}

class _Groups extends StatelessWidget {
  const _Groups(this.counts, {required this.marker});

  final Map<WordGroup, int> counts;
  final MarkerColor marker;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final all = counts.values.fold(0, (sum, count) => sum + count);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(texts.review_words, style: AppText.sectionTitle.copyWith(color: colors.ink)),
        ),
        for (final MapEntry(key: group, value: count) in counts.entries)
          Padding(
            padding: const EdgeInsets.only(top: Space.x3),
            child: MergeSemantics(
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(texts.review_group(group.name), style: AppText.body.copyWith(color: colors.pencil)),
                      ),
                      const SizedBox(width: Space.x4),
                      Text('$count', style: AppText.body.copyWith(color: colors.ink)),
                    ],
                  ),
                  const SizedBox(height: Space.x1),
                  // The number says it to a screen reader.
                  ExcludeSemantics(
                    child: ProgressLine(value: count / all, marker: marker, semanticLabel: ''),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
