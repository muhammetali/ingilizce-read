import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader/reader.dart';

import 'package:reader_app/assets.dart';
import 'package:reader_app/reader_page.dart';
import 'package:reader_app/settings.dart';
import 'package:reader_app/strings.dart';

void main() => runApp(const TrialApp());

class TrialApp extends StatefulWidget {
  const TrialApp({super.key, this.createEngine = JustAudioEngine.new, this.createClipPlayer = JustAudioClipPlayer.new});

  final AudioEngine Function() createEngine;
  final ClipPlayer Function() createClipPlayer;

  @override
  State<TrialApp> createState() => _TrialAppState();
}

class _TrialAppState extends State<TrialApp> {
  final _settings = ReaderSettings();

  @override
  void dispose() {
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _settings,
      builder: (context, _) {
        final chosen = _settings.theme;
        return MaterialApp(
          title: appName,
          debugShowCheckedModeBanner: false,
          // Without a choice the app follows the device.
          theme: buildAppTheme(chosen == null ? AppColors.white : AppColors.forPaper(chosen)),
          darkTheme: chosen == null ? buildAppTheme(AppColors.night) : null,
          home: StoryListPage(
            settings: _settings,
            createEngine: widget.createEngine,
            createClipPlayer: widget.createClipPlayer,
          ),
        );
      },
    );
  }
}

class StoryListPage extends StatefulWidget {
  const StoryListPage({super.key, required this.settings, required this.createEngine, required this.createClipPlayer});

  final ReaderSettings settings;
  final AudioEngine Function() createEngine;
  final ClipPlayer Function() createClipPlayer;

  @override
  State<StoryListPage> createState() => _StoryListPageState();
}

class _StoryListPageState extends State<StoryListPage> {
  late final Future<(List<Voice>, List<StorySummary>)> _content = _load();
  final _positions = <String, int>{};
  bool _opened = false;

  Future<(List<Voice>, List<StorySummary>)> _load() async =>
      (await loadVoices(), [for (final folder in storyFolders) await loadSummary(folder)]);

  void _open(StorySummary summary, List<Voice> voices) {
    final showHint = !_opened;
    _opened = true;
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ReaderPage(
            summary: summary,
            voices: voices,
            settings: widget.settings,
            createEngine: widget.createEngine,
            createClipPlayer: widget.createClipPlayer,
            positions: _positions,
            showHint: showHint,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Scaffold(
      body: SafeArea(
        child: FutureBuilder(
          future: _content,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Padding(
                padding: const EdgeInsets.all(Space.screen),
                child: Text(loadFailed, style: AppText.body.copyWith(color: colors.wrong)),
              );
            }
            final content = snapshot.data;
            if (content == null) return const SizedBox.shrink();
            final (voices, stories) = content;
            return ListView(
              padding: const EdgeInsets.all(Space.screen),
              children: [
                const Align(alignment: Alignment.centerLeft, child: Wordmark()),
                const SizedBox(height: Space.s5),
                for (final story in stories)
                  InkWell(
                    onTap: () => _open(story, voices),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 64),
                      padding: const EdgeInsets.symmetric(vertical: Space.s3),
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: colors.rule, width: 0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(story.title, style: AppText.storyTitle.copyWith(color: colors.ink)),
                          Text(story.supportTitle, style: AppText.bodySmall.copyWith(color: colors.pen)),
                          Text(story.level, style: AppText.caption.copyWith(color: colors.pencil)),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
