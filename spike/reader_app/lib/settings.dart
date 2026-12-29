import 'package:design_system/design_system.dart';
import 'package:flutter/foundation.dart';
import 'package:reader/reader.dart';

enum VoiceGender { female, male }

/// Playback speeds offered to the reader.
const slowSpeed = 0.75;
const calmSpeed = 0.85;
const normalSpeed = 1.0;

/// Until the reader chooses, beginners get calmer audio.
double defaultSpeed(String level) => level.startsWith('A') ? calmSpeed : normalSpeed;

/// Until the reader chooses, help fades as the level rises.
TranslationMode defaultTranslation(String level) => switch (level) {
  'A1' => TranslationMode.shown,
  'A2' => TranslationMode.onTap,
  _ => TranslationMode.hidden,
};

/// The reader's choices. A null choice means "the default for the level".
///
/// Kept in memory only here; the app stores them in its database.
class ReaderSettings extends ChangeNotifier {
  int _readingStep = AppText.defaultReadingStep;
  VoiceGender _voice = VoiceGender.female;
  double? _speed;
  PauseMode _pauseMode = PauseMode.oneSecond;
  PaperTheme? _theme;
  MarkerColor _marker = MarkerColor.yellow;
  TranslationMode? _translation;
  Duration _highlightLead = const Duration(milliseconds: 60);

  int get readingStep => _readingStep;
  VoiceGender get voice => _voice;
  PauseMode get pauseMode => _pauseMode;
  PaperTheme? get theme => _theme;
  MarkerColor get marker => _marker;
  Duration get highlightLead => _highlightLead;

  double speedFor(String level) => _speed ?? defaultSpeed(level);
  TranslationMode translationFor(String level) => _translation ?? defaultTranslation(level);

  set readingStep(int value) => _change(() => _readingStep = value);
  set voice(VoiceGender value) => _change(() => _voice = value);
  set speed(double value) => _change(() => _speed = value);
  set pauseMode(PauseMode value) => _change(() => _pauseMode = value);
  set theme(PaperTheme? value) => _change(() => _theme = value);
  set marker(MarkerColor value) => _change(() => _marker = value);
  set translation(TranslationMode value) => _change(() => _translation = value);
  set highlightLead(Duration value) => _change(() => _highlightLead = value);

  void _change(VoidCallback apply) {
    apply();
    notifyListeners();
  }
}
