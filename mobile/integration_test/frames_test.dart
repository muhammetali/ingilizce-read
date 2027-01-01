import 'dart:io';
import 'dart:typed_data';

import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:litline/core/device/screen_light.dart';
import 'package:litline/features/reader/presentation/reader_strings.dart';
import 'package:litline/l10n/generated/app_localizations_tr.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader/reader.dart';

/// Measures frame times on a phone, in profile mode, with a story longer than any that is published. It needs neither
/// the server nor the app's own data:
///
///     python3 tools/measure_frames.py android|iphone <device>
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized()
    ..framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  // A tap that lands nowhere must fail where it happens, not later.
  WidgetController.hitTestWarningShouldBeFatal = true;

  testWidgets('frames while reading and scrolling a long story', (tester) async {
    Future<void> wait(Duration time) => tester.pump(time);
    // Nobody touches the phone meanwhile, and one that locks itself ends the measuring.
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.listen(litScreenProvider, (_, _) {});
    final texts = AppLocalizationsTr();
    final story = _longStory();
    final silence = File('${Directory.systemTemp.path}/silence.wav')..writeAsBytesSync(_silence(story.duration));
    addTearDown(silence.deleteSync);
    final controller = ReaderController(engine: JustAudioEngine(volume: 0), words: JustAudioClipPlayer(volume: 0));
    addTearDown(controller.dispose);

    final opening = Stopwatch()..start();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(AppColors.white),
        home: ReaderView(
          controller: controller,
          strings: readerStrings(texts),
          readingStep: AppText.defaultReadingStep,
          marker: MarkerColor.yellow,
          translationMode: TranslationMode.shown,
          onTranslationModeChanged: (_) {},
          onClose: () {},
          onSettings: () {},
          onRetryAudio: () async {},
        ),
      ),
    );
    await controller.load(story, FileAudio(silence.path), words: FileAudio(silence.path));
    await tester.pump();
    expect(controller.phase, ReaderPhase.paused);
    final openMs = opening.elapsedMilliseconds;
    await wait(const Duration(seconds: 1));

    // The marker moving from word to word, with the page following.
    await tester.tap(find.byTooltip(texts.reader_play));
    await binding.watchPerformance(() => Future<void>.delayed(const Duration(seconds: 30)), reportKey: 'reading');
    expect(controller.finishedSentences, greaterThan(3), reason: 'the story must have moved on');

    // Jumping ahead makes the page travel.
    await binding.watchPerformance(() async {
      for (var i = 0; i < 15; i++) {
        await tester.tap(find.byTooltip(texts.reader_next));
        await wait(const Duration(milliseconds: 500));
      }
    }, reportKey: 'jumping');

    await tester.tap(find.byTooltip(texts.reader_pause));
    await wait(const Duration(seconds: 1));
    await binding.watchPerformance(() async {
      for (var i = 0; i < 6; i++) {
        await tester.fling(find.byType(SingleChildScrollView), Offset(0, i < 3 ? -500 : 500), 3000);
        await wait(const Duration(seconds: 1));
      }
    }, reportKey: 'scrolling');

    binding.reportData!['open_ms'] = openMs;
    binding.reportData!['refresh_rate'] = tester.view.display.refreshRate;
  });
}

/// 90 sentences, 660 words, each word a little longer than a third of a second.
ReaderStory _longStory() {
  const texts = [
    'Deniz gets on the bus and looks out of the window.',
    'The driver looks at the ticket.',
    'It is raining, and the streets are very quiet this morning.',
    '"This is the wrong bus," he says.',
    'She opens her bag again.',
    'Nobody knows the way.',
  ];
  const wordMs = 360;
  const silenceMs = 300;
  var now = silenceMs;
  final sentences = <ReaderSentence>[];
  for (var index = 0; index < 90; index++) {
    final text = texts[index % texts.length];
    final start = now;
    final tokens = <ReaderToken>[];
    for (final word in RegExp(r'\w+').allMatches(text)) {
      tokens.add(
        ReaderToken(
          index: tokens.length,
          start: word.start,
          end: word.end,
          startMs: now,
          endMs: now += wordMs,
          clip: const AudioClip(
            from: Duration.zero,
            to: Duration(milliseconds: wordMs),
          ),
          lemma: word[0]!,
          pos: 'NOUN',
          gloss: word[0],
        ),
      );
    }
    sentences.add(
      ReaderSentence(index: index, text: text, translation: text, tokens: tokens, startMs: start, endMs: now),
    );
    now += silenceMs;
  }
  return ReaderStory(
    title: 'A Long Story',
    supportTitle: 'Uzun bir hikâye',
    paragraphs: [
      for (var first = 0; first < sentences.length; first += 5) [for (var i = first; i < first + 5; i++) i],
    ],
    sentences: sentences,
    duration: Duration(milliseconds: now),
  );
}

/// A WAV file with nothing to hear: 8000 samples of one byte for each second.
Uint8List _silence(Duration length) {
  const rate = 8000;
  final samples = length.inMilliseconds * rate ~/ 1000;
  final bytes = Uint8List(44 + samples)..fillRange(44, 44 + samples, 128);
  final header = ByteData.sublistView(bytes, 0, 44);
  void name(int at, String text) => bytes.setAll(at, text.codeUnits);
  name(0, 'RIFF');
  header.setUint32(4, 36 + samples, Endian.little);
  name(8, 'WAVEfmt ');
  header
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little) // PCM
    ..setUint16(22, 1, Endian.little) // one channel
    ..setUint32(24, rate, Endian.little)
    ..setUint32(28, rate, Endian.little)
    ..setUint16(32, 1, Endian.little)
    ..setUint16(34, 8, Endian.little);
  name(36, 'data');
  header.setUint32(40, samples, Endian.little);
  return bytes;
}
