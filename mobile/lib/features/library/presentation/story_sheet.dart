import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/content/stored_stories.dart';
import 'package:litline/features/library/application/library.dart';
import 'package:litline/features/library/application/story_words.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// What can be done with a story besides reading on.
Future<void> showStorySheet(BuildContext context, LibraryStory story, {required VoidCallback onRestart}) =>
    showAppSheet<void>(context, builder: (_) => _StorySheet(story, onRestart: onRestart));

class _StorySheet extends ConsumerStatefulWidget {
  const _StorySheet(this.story, {required this.onRestart});

  final LibraryStory story;
  final VoidCallback onRestart;

  @override
  ConsumerState<_StorySheet> createState() => _StorySheetState();
}

class _StorySheetState extends ConsumerState<_StorySheet> {
  bool _showsWords = false;

  void _restart() {
    Navigator.pop(context);
    widget.onRestart();
  }

  void _remove() {
    Navigator.pop(context);
    ref.read(storedStoriesProvider).remove(widget.story.story.id);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final story = widget.story;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(story.story.title, style: AppText.storyTitle.copyWith(color: colors.ink)),
        ),
        Text(story.story.titleSupport, style: AppText.bodySmall.copyWith(color: colors.pen)),
        const SizedBox(height: Space.s3),
        if (_showsWords)
          _Words(story.story.id)
        else ...[
          if (story.sentencesRead > 0)
            SheetAction(icon: Icons.replay_rounded, label: texts.library_story_restart, onPressed: _restart),
          SheetAction(
            icon: Icons.style_rounded,
            label: texts.library_story_words,
            onPressed: () => setState(() => _showsWords = true),
          ),
          if (story.isOnPhone)
            SheetAction(icon: Icons.delete_outline_rounded, label: texts.library_story_remove, onPressed: _remove),
        ],
      ],
    );
  }
}

class _Words extends ConsumerWidget {
  const _Words(this.storyId);

  final String storyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    return switch (ref.watch(storyWordsProvider(storyId))) {
      AsyncData(value: final words) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(texts.library_words_title, style: AppText.sectionTitle.copyWith(color: colors.ink)),
          ),
          for (final (:word, :gloss) in words)
            Padding(
              padding: const EdgeInsets.only(top: Space.s3),
              child: MergeSemantics(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(word, style: AppText.bodyEnglish.copyWith(color: colors.ink)),
                    ),
                    const SizedBox(width: Space.s4),
                    Expanded(
                      child: Text(gloss, style: AppText.body.copyWith(color: colors.pen)),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      AsyncError() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(texts.library_words_failed_title, style: AppText.sectionTitle.copyWith(color: colors.ink)),
          const SizedBox(height: Space.s1),
          Text(texts.catalog_failed_body, style: AppText.body.copyWith(color: colors.pencil)),
          const SizedBox(height: Space.s5),
          AppButton(
            label: texts.catalog_failed_action,
            kind: AppButtonKind.secondary,
            onPressed: () => ref.invalidate(storyWordsProvider(storyId)),
          ),
        ],
      ),
      AsyncLoading() => Padding(
        padding: const EdgeInsets.all(Space.s6),
        child: Center(child: CircularProgressIndicator(semanticsLabel: texts.library_words_loading)),
      ),
    };
  }
}
