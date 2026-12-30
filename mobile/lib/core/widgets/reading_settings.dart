import 'package:api_client/api_client.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/content/voices.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/error_log.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader/reader.dart';

/// How the stories look and sound. Every change holds at once, for the page behind it as well. What was not chosen
/// yet is shown as it is for [level]. [voiceNote] stands under the voices.
Future<void> showReadingSettings(BuildContext context, {required String level, Widget? voiceNote}) =>
    showAppSheet<void>(
      context,
      builder: (_) => _ReadingSettings(level: level, voiceNote: voiceNote),
    );

class _ReadingSettings extends ConsumerStatefulWidget {
  const _ReadingSettings({required this.level, this.voiceNote});

  final String level;
  final Widget? voiceNote;

  @override
  ConsumerState<_ReadingSettings> createState() => _ReadingSettingsState();
}

class _ReadingSettingsState extends ConsumerState<_ReadingSettings> {
  /// Whether the last choice could not be kept.
  bool _isLost = false;

  Future<void> _choose<T extends Object>(Choice<T> choice, T value) async {
    final isKept = await attempt(ref.read(preferencesStoreProvider).choose(choice, value));
    if (mounted) setState(() => _isLost = !isKept);
  }

  @override
  Widget build(BuildContext context) {
    final _ReadingSettings(:level, :voiceNote) = widget;
    final texts = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final preferences = ref.watch(preferencesProvider);
    final voices = ref.watch(voicesProvider).value ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(texts.reading_settings, style: AppText.sectionTitle.copyWith(color: colors.ink)),
        ),
        // A toast would lie behind the sheet.
        if (_isLost)
          Semantics(
            liveRegion: true,
            child: Text(texts.save_failed, style: AppText.caption.copyWith(color: colors.wrong)),
          ),
        _Setting(
          name: texts.reading_size,
          child: _SizeSlider(step: preferences.readingStep, onChanged: (step) => _choose(Choice.readingStep, step)),
        ),
        if (voices.isNotEmpty) ...[
          _Setting(
            name: texts.reading_voice,
            child: SegmentedChoice(
              options: [for (final voice in voices) (voice.code, _nameOf(texts, voice, voices))],
              value: _voiceOf(preferences, voices).code,
              onChanged: (code) => _choose(Choice.voice, code),
            ),
          ),
          ?voiceNote,
        ],
        _Setting(
          name: texts.reading_speed,
          child: SegmentedChoice(
            options: [
              (ReadingSpeed.slow, texts.reading_speed_slow),
              (ReadingSpeed.calm, texts.reading_speed_calm),
              (ReadingSpeed.normal, texts.reading_speed_normal),
            ],
            value: preferences.speedFor(level),
            onChanged: (speed) => _choose(Choice.speed, speed),
          ),
        ),
        _Setting(
          name: texts.reading_pause,
          child: SegmentedChoice(
            options: [
              (PauseMode.none, texts.reading_pause_none),
              (PauseMode.oneSecond, texts.reading_pause_one),
              (PauseMode.twoSeconds, texts.reading_pause_two),
              (PauseMode.tap, texts.reading_pause_tap),
            ],
            value: preferences.pause,
            onChanged: (pause) => _choose(Choice.pause, pause),
          ),
        ),
        _Setting(
          name: texts.reading_theme,
          child: SegmentedChoice(
            options: [
              (PaperTheme.white, texts.reading_theme_white),
              (PaperTheme.straw, texts.reading_theme_straw),
              (PaperTheme.night, texts.reading_theme_night),
            ],
            value: preferences.theme ?? (colors.brightness == Brightness.dark ? PaperTheme.night : PaperTheme.white),
            onChanged: (theme) => _choose(Choice.theme, theme),
          ),
        ),
        _Setting(
          name: texts.reading_marker,
          child: MarkerChoice(
            value: preferences.marker,
            nameOf: (marker) => switch (marker) {
              MarkerColor.yellow => texts.reading_marker_yellow,
              MarkerColor.green => texts.reading_marker_green,
              MarkerColor.pink => texts.reading_marker_pink,
              MarkerColor.orange => texts.reading_marker_orange,
              MarkerColor.blue => texts.reading_marker_blue,
            },
            onChanged: (marker) => _choose(Choice.marker, marker),
          ),
        ),
      ],
    );
  }

  /// The one that reads the stories now: the standard one also takes the place of a voice that the course lost.
  static VoiceRow _voiceOf(Preferences preferences, List<VoiceRow> voices) =>
      voices.where((voice) => voice.code == preferences.voice).firstOrNull ??
      voices.firstWhere((voice) => voice.isDefault, orElse: () => voices.first);

  /// What tells the voices apart for a listener; their own names where that is not enough.
  static String _nameOf(AppLocalizations texts, VoiceRow voice, List<VoiceRow> voices) {
    final isOnly = voices.where((other) => other.gender == voice.gender).length == 1;
    return switch (CatalogVoiceGender.fromJson(voice.gender)) {
      CatalogVoiceGender.female when isOnly => texts.reading_voice_female,
      CatalogVoiceGender.male when isOnly => texts.reading_voice_male,
      _ => voice.name,
    };
  }
}

class _Setting extends StatelessWidget {
  const _Setting({required this.name, required this.child});

  final String name;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Space.s4),
    // Said before the first of its choices.
    child: Semantics(
      container: true,
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(name, style: AppText.label.copyWith(color: AppColors.of(context).ink)),
          const SizedBox(height: Space.s2),
          child,
        ],
      ),
    ),
  );
}

/// From a small letter to a large one, as the stories are set.
class _SizeSlider extends StatelessWidget {
  const _SizeSlider({required this.step, required this.onChanged});

  final int step;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    const steps = AppText.readingSteps;
    return Row(
      children: [
        _letter(context, steps.first),
        Expanded(
          child: Slider(
            value: step.toDouble(),
            max: steps.length - 1,
            divisions: steps.length - 1,
            semanticFormatterCallback: (value) =>
                AppLocalizations.of(context).reading_size_value(value.round() + 1, steps.length),
            onChanged: (value) {
              if (value.round() != step) onChanged(value.round());
            },
          ),
        ),
        _letter(context, steps.last),
      ],
    );
  }

  Widget _letter(BuildContext context, ReadingStep step) => ExcludeSemantics(
    child: Text(
      AppLocalizations.of(context).reading_size_letter,
      textScaler: TextScaler.noScaling,
      style: AppText.english(step.englishSize, step.englishHeight, color: AppColors.of(context).ink),
    ),
  );
}
