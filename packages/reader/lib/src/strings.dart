import 'package:flutter/foundation.dart';
import 'package:reader/src/reader_controls.dart';

/// How translations are shown while reading.
enum TranslationMode { shown, onTap, hidden }

/// Every text the reader shows. The app supplies them in the reader's language.
@immutable
class ReaderStrings {
  const ReaderStrings({
    required this.close,
    required this.controls,
    required this.translationShown,
    required this.translationOnTap,
    required this.translationHidden,
    required this.speakWord,
    required this.backToReading,
    required this.openSentence,
    required this.listenSentence,
    required this.listenSlowly,
    required this.audioErrorTitle,
    required this.audioErrorBody,
    required this.audioRetry,
    required this.audioRetrying,
    required this.soundRefusedTitle,
    required this.soundRefusedBody,
    required this.wordSilent,
    required this.showTranslation,
    required this.hideTranslation,
    required this.tapToReadOn,
    required this.progress,
    required this.dictionaryLine,
  });

  final String close;
  final ReaderControlLabels controls;
  final String translationShown;
  final String translationOnTap;
  final String translationHidden;
  final String speakWord;
  final String backToReading;

  /// What a long press on a sentence does, for a screen reader.
  final String openSentence;

  /// What a tap on a sentence does while translations wait for one, for a screen reader.
  final String showTranslation;
  final String hideTranslation;

  /// Shown while the story waits for a tap between two sentences.
  final String tapToReadOn;
  final String listenSentence;
  final String listenSlowly;
  final String audioErrorTitle;
  final String audioErrorBody;
  final String audioRetry;

  /// Said by a screen reader while the story is fetched once more.
  final String audioRetrying;

  /// The device does not let the story be heard now, as during a call.
  final String soundRefusedTitle;
  final String soundRefusedBody;

  /// In the bubble of a word whose recording could not be played.
  final String wordSilent;
  final String Function(int done, int total) progress;

  /// Dictionary form and word type, such as "get, fiil".
  final String Function(String lemma, String pos) dictionaryLine;

  String translationName(TranslationMode mode) => switch (mode) {
    TranslationMode.shown => translationShown,
    TranslationMode.onTap => translationOnTap,
    TranslationMode.hidden => translationHidden,
  };
}
