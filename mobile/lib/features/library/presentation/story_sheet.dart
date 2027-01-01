import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/content/stored_stories.dart';
import 'package:litline/core/error_log.dart';
import 'package:litline/core/widgets/word_list.dart';
import 'package:litline/features/library/application/library.dart';
import 'package:litline/features/library/application/story_words.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// What can be done with a story besides reading on. A story that the reader removes from the phone is gone when this
/// ends, or the page has said that it could not be removed.
Future<void> showStorySheet(BuildContext context, LibraryStory story, {required VoidCallback onRestart}) async {
  final wantsRemoval = await showAppSheet<bool>(context, builder: (_) => _StorySheet(story, onRestart: onRestart));
  if (wantsRemoval != true || !context.mounted) return;
  final texts = AppLocalizations.of(context);
  final stories = ProviderScope.containerOf(context).read(storedStoriesProvider);
  final isRemoved = await attempt(stories.remove(story.story.id));
  if (!context.mounted) return;
  showAppToast(context, isRemoved ? texts.library_story_removed : texts.library_story_remove_failed);
}

class _StorySheet extends StatefulWidget {
  const _StorySheet(this.story, {required this.onRestart});

  final LibraryStory story;
  final VoidCallback onRestart;

  @override
  State<_StorySheet> createState() => _StorySheetState();
}

class _StorySheetState extends State<_StorySheet> {
  bool _showsWords = false;

  void _restart() {
    Navigator.pop(context);
    widget.onRestart();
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
          child: LearnedText(story.story.title, style: AppText.storyTitle.copyWith(color: colors.ink)),
        ),
        Text(story.story.titleSupport, style: AppText.bodySmall.copyWith(color: colors.pen)),
        const SizedBox(height: Space.x3),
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
            SheetAction(
              icon: Icons.delete_outline_rounded,
              label: texts.library_story_remove,
              // The page below does it: it is still there to say how it went.
              onPressed: () => Navigator.pop(context, true),
            ),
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
      AsyncData(value: final words) => WordList(title: texts.library_words_title, words: words),
      AsyncError() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(texts.library_words_failed_title, style: AppText.sectionTitle.copyWith(color: colors.ink)),
          const SizedBox(height: Space.x1),
          Text(texts.catalog_failed_body, style: AppText.body.copyWith(color: colors.pencil)),
          const SizedBox(height: Space.x5),
          AppButton(
            label: texts.try_again,
            kind: AppButtonKind.secondary,
            onPressed: () => ref.invalidate(storyWordsProvider(storyId)),
          ),
        ],
      ),
      AsyncLoading() => Padding(
        padding: const EdgeInsets.all(Space.x6),
        child: Center(child: CircularProgressIndicator(semanticsLabel: texts.library_words_loading)),
      ),
    };
  }
}
