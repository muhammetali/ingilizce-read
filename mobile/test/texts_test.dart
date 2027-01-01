import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// What the texts of the app have in common, whatever they say (plan/05-tasarim-sistemi.md, section 8).
void main() {
  final file = jsonDecode(File('lib/l10n/app_tr.arb').readAsStringSync()) as Map<String, dynamic>;
  final texts = {
    for (final MapEntry(:key, :value) in file.entries)
      if (!key.startsWith('@')) key: value as String,
  };

  test('two settings that wait for a touch are told apart by their names', () {
    expect(texts['reader_translation_on_tap'], isNot(texts['reading_pause_tap']));
  });

  test('the reader is told how long they read: a story can be read without its sound', () {
    expect(texts['story_end_summary'], isNot(contains('dinle')));
  });

  test('what stands alone when something has failed says what to do as well', () {
    // None of these has a second line or a button beside it.
    const alone = ['reading_voice_failed', 'downloads_remove_failed', 'review_audio_failed', 'page_failed'];
    final whatHappenedAndWhatToDo = RegExp(r'^[^.]+\. \S.*$');
    for (final key in alone) {
      expect(texts[key], matches(whatHappenedAndWhatToDo), reason: key);
    }
  });

  test('a button that goes on says so in one way', () {
    expect({
      for (final text in texts.values)
        if (text.startsWith('Devam')) text,
    }, hasLength(1));
  });

  test('how many there are of something is not written into a text', () {
    expect(texts['onboarding_step'], isNot(contains(RegExp(r'\d'))));
  });

  test('a word has one name', () {
    expect([
      for (final MapEntry(:key, :value) in texts.entries)
        if (value.contains('sözcük')) key,
    ], isEmpty);
  });
}
