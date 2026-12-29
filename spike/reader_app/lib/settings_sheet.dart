import 'package:design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader/reader.dart';

import 'package:reader_app/settings.dart';
import 'package:reader_app/strings.dart';

/// Reading settings. Every change applies at once to the page behind.
class SettingsSheet extends StatelessWidget {
  const SettingsSheet({super.key, required this.settings, required this.level});

  final ReaderSettings settings;
  final String level;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final colors = AppColors.of(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _label(colors, settingSize),
            Row(
              children: [
                Text('A', style: AppText.english(17, 1.2, color: colors.ink)),
                Expanded(
                  child: Slider(
                    value: settings.readingStep.toDouble(),
                    max: AppText.readingSteps.length - 1,
                    divisions: AppText.readingSteps.length - 1,
                    label: '${settings.readingStep + 1}',
                    onChanged: (value) => settings.readingStep = value.round(),
                  ),
                ),
                Text('A', style: AppText.english(26, 1.2, color: colors.ink)),
              ],
            ),
            _label(colors, settingVoice),
            SegmentedChoice<VoiceGender>(
              options: const [(VoiceGender.female, voiceFemale), (VoiceGender.male, voiceMale)],
              value: settings.voice,
              onChanged: (value) => settings.voice = value,
            ),
            _label(colors, settingSpeed),
            SegmentedChoice<double>(
              options: const [(slowSpeed, speedSlow), (calmSpeed, speedCalm), (normalSpeed, speedNormal)],
              value: settings.speedFor(level),
              onChanged: (value) => settings.speed = value,
            ),
            _label(colors, settingPause),
            SegmentedChoice<PauseMode>(
              options: const [
                (PauseMode.none, pauseNone),
                (PauseMode.oneSecond, pauseOne),
                (PauseMode.twoSeconds, pauseTwo),
                (PauseMode.tap, pauseTap),
              ],
              value: settings.pauseMode,
              onChanged: (value) => settings.pauseMode = value,
            ),
            _label(colors, settingTheme),
            SegmentedChoice<PaperTheme>(
              options: const [
                (PaperTheme.white, themeWhite),
                (PaperTheme.straw, themeStraw),
                (PaperTheme.night, themeNight),
              ],
              value: settings.theme ?? (colors.brightness == Brightness.dark ? PaperTheme.night : PaperTheme.white),
              onChanged: (value) => settings.theme = value,
            ),
            _label(colors, settingLead),
            SegmentedChoice<int>(
              options: const [(0, '0 ms'), (60, '60 ms'), (120, '120 ms')],
              value: settings.highlightLead.inMilliseconds,
              onChanged: (value) => settings.highlightLead = Duration(milliseconds: value),
            ),
            _label(colors, settingMarker),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final marker in MarkerColor.values)
                  Semantics(
                    button: true,
                    selected: settings.marker == marker,
                    label: markerNames[marker],
                    child: InkResponse(
                      onTap: () => settings.marker = marker,
                      child: Container(
                        width: Space.tapTarget,
                        height: Space.tapTarget,
                        decoration: BoxDecoration(
                          color: marker.color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: settings.marker == marker ? colors.ink : colors.rule,
                            width: settings.marker == marker ? 3 : 1,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _label(AppColors colors, String text) => Padding(
    padding: const EdgeInsets.only(top: Space.s4, bottom: Space.s2),
    child: Text(text, style: AppText.label.copyWith(color: colors.ink)),
  );
}
