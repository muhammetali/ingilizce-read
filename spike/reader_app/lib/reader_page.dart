import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader/reader.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'package:reader_app/assets.dart';
import 'package:reader_app/settings.dart';
import 'package:reader_app/settings_sheet.dart';
import 'package:reader_app/strings.dart';

class ReaderPage extends StatefulWidget {
  const ReaderPage({
    super.key,
    required this.summary,
    required this.voices,
    required this.settings,
    required this.positions,
    required this.createEngine,
    required this.createClipPlayer,
    this.showHint = false,
  });

  final StorySummary summary;
  final List<Voice> voices;
  final ReaderSettings settings;
  final AudioEngine Function() createEngine;
  final ClipPlayer Function() createClipPlayer;

  /// The sentence each unfinished story was left at.
  final Map<String, int> positions;
  final bool showHint;

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  late final ReaderController _controller = ReaderController(
    engine: widget.createEngine(),
    words: widget.createClipPlayer(),
    highlightLead: _settings.highlightLead,
    pauseMode: _settings.pauseMode,
    speed: _settings.speedFor(_level),
  );
  late VoiceGender _voice = _settings.voice;

  ReaderSettings get _settings => widget.settings;
  String get _level => widget.summary.level;
  String get _folder => widget.summary.folder;

  @override
  void initState() {
    super.initState();
    _settings.addListener(_applySettings);
    unawaited(WakelockPlus.enable());
    unawaited(_load(startSentence: widget.positions[_folder] ?? 0));
  }

  @override
  void dispose() {
    _settings.removeListener(_applySettings);
    unawaited(WakelockPlus.disable());
    if (_controller.phase == ReaderPhase.finished) {
      widget.positions.remove(_folder);
    } else if (_controller.story != null) {
      widget.positions[_folder] = _controller.currentSentence;
    }
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load({required int startSentence, bool autoPlay = false}) async {
    final wanted = _voice;
    final voice = widget.voices.firstWhere((voice) => voice.gender == wanted, orElse: () => widget.voices.first);
    final (:story, :audio, :words) = await loadNarration(_folder, voice);
    // Another voice may have been chosen while this one was being read.
    if (!mounted || wanted != _voice) return;
    await _controller.load(
      story,
      audio,
      words: words,
      startSentence: startSentence,
      finishedSentences: _controller.finishedSentences,
      autoPlay: autoPlay,
    );
  }

  void _applySettings() {
    _controller.highlightLead = _settings.highlightLead;
    if (_settings.pauseMode != _controller.pauseMode) {
      _controller.setPauseMode(_settings.pauseMode);
    }
    final speed = _settings.speedFor(_level);
    if (speed != _controller.speed) unawaited(_controller.setSpeed(speed));
    if (_settings.voice != _voice) {
      _voice = _settings.voice;
      unawaited(_load(startSentence: _controller.currentSentence, autoPlay: _controller.isRunning));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _settings,
      builder: (context, _) => ReaderView(
        controller: _controller,
        strings: readerStrings,
        readingStep: _settings.readingStep,
        marker: _settings.marker,
        translationMode: _settings.translationFor(_level),
        onTranslationModeChanged: (mode) => _settings.translation = mode,
        onClose: () => Navigator.of(context).pop(),
        onSettings: () => unawaited(
          showAppSheet<void>(
            context,
            builder: (_) => SettingsSheet(settings: _settings, level: _level),
          ),
        ),
        onRetryAudio: () => unawaited(_load(startSentence: _controller.currentSentence)),
        hint: widget.showHint ? firstTimeHint : null,
      ),
    );
  }
}
