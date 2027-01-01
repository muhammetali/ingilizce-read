import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:reader/reader.dart';

ReaderStrings readerStrings(AppLocalizations texts) => ReaderStrings(
  close: texts.close,
  controls: ReaderControlLabels(
    previous: texts.reader_previous,
    play: texts.reader_play,
    pause: texts.reader_pause,
    next: texts.reader_next,
    settings: texts.reading_settings,
  ),
  translationShown: texts.reader_translation_shown,
  translationOnTap: texts.reader_translation_on_tap,
  translationHidden: texts.reader_translation_hidden,
  speakWord: texts.reader_speak_word,
  backToReading: texts.reader_back_to_reading,
  openSentence: texts.reader_open_sentence,
  showTranslation: texts.reader_show_translation,
  hideTranslation: texts.reader_hide_translation,
  tapToReadOn: texts.reader_tap_to_read_on,
  listenSentence: texts.listen_sentence,
  listenSlowly: texts.reader_listen_slowly,
  audioErrorTitle: texts.reader_audio_failed_title,
  audioErrorBody: texts.reader_audio_failed_body,
  audioRetry: texts.reader_audio_failed_action,
  audioRetrying: texts.reader_audio_fetching,
  soundRefusedTitle: texts.reader_sound_refused_title,
  soundRefusedBody: texts.reader_sound_refused_body,
  wordSilent: texts.reader_word_silent,
  progress: texts.story_position_label,
  dictionaryLine: (lemma, pos) {
    final kind = texts.word_pos(pos);
    return kind.isEmpty ? lemma : texts.word_dictionary_line(lemma, kind);
  },
);
