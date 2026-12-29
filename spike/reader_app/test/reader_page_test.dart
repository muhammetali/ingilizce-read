import 'dart:async';
import 'dart:convert';

import 'package:design_system/design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader/reader.dart';
import 'package:reader_app/assets.dart';
import 'package:reader_app/reader_page.dart';
import 'package:reader_app/settings.dart';

const _wakelock = 'dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.toggle';
const _voices = [Voice(code: 'f', gender: VoiceGender.female), Voice(code: 'm', gender: VoiceGender.male)];
const _summary = StorySummary(folder: 'sample', title: 'Sample', supportTitle: 'Örnek', level: 'A1');

class _Engine implements AudioEngine {
  AudioLocation? loaded;

  @override
  Future<void> load(AudioLocation location) async => loaded = location;
  @override
  Duration get position => Duration.zero;
  @override
  Future<void> play() async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> seek(Duration position) async {}
  @override
  Future<void> setSpeed(double speed) async {}
  @override
  Stream<void> get completed => const Stream.empty();
  @override
  Stream<void> get interrupted => const Stream.empty();
  @override
  Future<void> dispose() async {}
}

class _Clips implements ClipPlayer {
  AudioLocation? loaded;

  @override
  Future<void> load(AudioLocation location) async => loaded = location;
  @override
  Future<void> play(AudioClip clip) async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

/// Three one-word sentences, as the pack files hold them.
Map<String, Object?> _file(String name) => switch (name) {
  'base.json' => {
    'title': 'Sample',
    'level': 'A1',
    'paragraphs': [
      [0, 1, 2],
    ],
    'sentences': [
      for (var i = 0; i < 3; i++)
        {
          'index': i,
          'text': 'Go.',
          'chunks': <Object?>[],
          'tokens': [
            {'start': 0, 'end': 2, 'lemma': 'go', 'pos': 'VERB', 'lexeme': 'go|VERB'},
          ],
        },
    ],
  },
  'support-tr.json' => {
    'base_hash': 'abc',
    'title': 'Örnek',
    'sentences': [
      for (var i = 0; i < 3; i++)
        {
          'translation': 'Git.',
          'note': null,
          'chunks': <Object?>[],
          'tokens': [
            {'gloss': 'git', 'note': null},
          ],
        },
    ],
  },
  'words-f.json' || 'words-m.json' => {
    'base_hash': 'abc',
    'clips': [
      [0, 700],
    ],
    'sentences': [
      [0],
      [0],
      [0],
    ],
  },
  _ => {
    'base_hash': 'abc',
    'duration_ms': 3000,
    'sentences': [
      for (var i = 0; i < 3; i++)
        {
          'start_ms': i * 1000,
          'end_ms': i * 1000 + 500,
          'tokens': [
            [0, i * 1000, i * 1000 + 500],
          ],
        },
    ],
  },
};

void main() {
  /// Files whose reading waits until the test lets them through.
  final gates = <String, Completer<void>>{};
  late _Engine engine;
  late _Clips clips;
  late ReaderSettings settings;
  late Map<String, int> positions;

  setUp(() {
    gates.clear();
    rootBundle.clear();
    engine = _Engine();
    clips = _Clips();
    settings = ReaderSettings();
    positions = {};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      ..setMockMessageHandler(_wakelock, (_) async => const StandardMessageCodec().encodeMessage(<Object?>[null]))
      ..setMockMessageHandler('flutter/assets', (message) async {
        final path = utf8.decode(message!.buffer.asUint8List(message.offsetInBytes, message.lengthInBytes));
        if (!path.contains('/sample/')) return null;
        final name = path.split('/').last;
        await gates[name]?.future;
        return ByteData.sublistView(utf8.encode(jsonEncode(_file(name))));
      });
  });

  Future<void> open(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(AppColors.white),
      home: ReaderPage(
        summary: _summary,
        voices: _voices,
        settings: settings,
        positions: positions,
        createEngine: () => engine,
        createClipPlayer: () => clips,
      ),
    ),
  );

  ReaderController controllerOf(WidgetTester tester) => tester.widget<ReaderView>(find.byType(ReaderView)).controller;

  testWidgets('closing the page before the story is read keeps the place', (tester) async {
    positions['sample'] = 2;
    gates['base.json'] = Completer<void>();
    await open(tester);
    await tester.pumpWidget(const SizedBox());
    expect(positions['sample'], 2);
    gates['base.json']!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('leaving the page remembers the sentence', (tester) async {
    await open(tester);
    await tester.pumpAndSettle();
    await controllerOf(tester).nextSentence();
    await tester.pumpWidget(const SizedBox());
    expect(positions['sample'], 1);
  });

  testWidgets('of two quick voice changes the last one wins', (tester) async {
    await open(tester);
    await tester.pumpAndSettle();
    gates['timings-m.json'] = Completer<void>();
    settings.voice = VoiceGender.male;
    await tester.pump();
    settings.voice = VoiceGender.female;
    await tester.pumpAndSettle();
    gates['timings-m.json']!.complete();
    await tester.pumpAndSettle();
    expect(engine.loaded!.path, endsWith('audio-f.m4a'));
  });

  testWidgets('another voice keeps the progress of a reader who went back', (tester) async {
    positions['sample'] = 2;
    await open(tester);
    await tester.pumpAndSettle();
    await controllerOf(tester).seekToSentence(0);
    settings.voice = VoiceGender.male;
    await tester.pumpAndSettle();
    expect(engine.loaded!.path, endsWith('audio-m.m4a'));
    expect(clips.loaded!.path, endsWith('words-m.m4a'), reason: 'words are spoken by the chosen voice');
    expect(controllerOf(tester).currentSentence, 0);
    expect(controllerOf(tester).finishedSentences, 2);
  });
}
