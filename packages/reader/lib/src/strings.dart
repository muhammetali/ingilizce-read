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
  final String listenSentence;
  final String listenSlowly;
  final String audioErrorTitle;
  final String audioErrorBody;
  final String audioRetry;
  final String Function(int done, int total) progress;

  /// Dictionary form and word type, such as "get, fiil".
  final String Function(String lemma, String pos) dictionaryLine;

  String translationName(TranslationMode mode) => switch (mode) {
    TranslationMode.shown => translationShown,
    TranslationMode.onTap => translationOnTap,
    TranslationMode.hidden => translationHidden,
  };
}
