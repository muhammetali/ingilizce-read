import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:reader/reader.dart';

import 'package:reader_app/pack.dart';
import 'package:reader_app/settings.dart';

const storyFolders = ['wrong-bus', 'missing-keys', 'long-story'];
const _root = 'assets/generated';

class Voice {
  const Voice({required this.code, required this.gender});

  final String code;
  final VoiceGender gender;
}

class StorySummary {
  const StorySummary({required this.folder, required this.title, required this.supportTitle, required this.level});

  final String folder;
  final String title;
  final String supportTitle;
  final String level;
}

Future<Map<String, Object?>> _json(String path) async =>
    jsonDecode(await rootBundle.loadString('$_root/$path')) as Map<String, Object?>;

Future<List<Voice>> loadVoices() async {
  final voices = (await _json('voices.json'))['voices']! as List<Object?>;
  return [
    for (final voice in voices.cast<Map<String, Object?>>())
      Voice(code: voice['code']! as String, gender: VoiceGender.values.byName(voice['gender']! as String)),
  ];
}

Future<StorySummary> loadSummary(String folder) async {
  final base = await _json('$folder/base.json');
  final support = await _json('$folder/support-tr.json');
  return StorySummary(
    folder: folder,
    title: base['title']! as String,
    supportTitle: support['title']! as String,
    level: base['level']! as String,
  );
}

/// The story as narrated by one voice, and where its audio and its single words are.
Future<({ReaderStory story, AudioLocation audio, AudioLocation words})> loadNarration(
  String folder,
  Voice voice,
) async {
  final story = readStory(
    base: await _json('$folder/base.json'),
    support: await _json('$folder/support-tr.json'),
    timings: await _json('$folder/timings-${voice.code}.json'),
    words: await _json('$folder/words-${voice.code}.json'),
  );
  return (
    story: story,
    audio: AssetAudio('$_root/$folder/audio-${voice.code}.m4a'),
    words: AssetAudio('$_root/$folder/words-${voice.code}.m4a'),
  );
}
