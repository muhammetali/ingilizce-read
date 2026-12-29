import 'package:design_system/design_system.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader/reader.dart';
import 'package:reader_app/main.dart';

/// Drives the trial app on a device with the real audio player, muted.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized()
    ..framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  Future<void> wait(WidgetTester tester, Duration time) => tester.pump(time);

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
      await wait(tester, const Duration(milliseconds: 100));
    }
    expect(finder, findsWidgets);
  }

  var readable = defaultTargetPlatform != TargetPlatform.android;

  Future<void> shot(WidgetTester tester, String name) async {
    if (!readable) {
      // Android can only be photographed after this.
      await binding.convertFlutterSurfaceToImage();
      readable = true;
    }
    await wait(tester, const Duration(milliseconds: 500));
    await binding.takeScreenshot(name);
  }

  ReaderController controllerOf(WidgetTester tester) => tester.widget<ReaderView>(find.byType(ReaderView)).controller;

  Offset wordCentre(WidgetTester tester, int sentence, int token) {
    final text = controllerOf(tester).story!.sentences[sentence];
    final paragraph = tester.renderObject<RenderParagraph>(
      find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText() == text.text).first,
    );
    final word = text.tokens[token];
    final box = paragraph
        .getBoxesForSelection(TextSelection(baseOffset: word.start, extentOffset: word.end))
        .first
        .toRect();
    return paragraph.localToGlobal(box.center);
  }

  /// Positions the marker visits while the story plays for [time].
  Future<List<TokenRef>> follow(WidgetTester tester, Duration time) async {
    final seen = <TokenRef>[];
    final end = DateTime.now().add(time);
    while (DateTime.now().isBefore(end)) {
      await wait(tester, const Duration(milliseconds: 40));
      final token = controllerOf(tester).activeToken.value;
      if (token != null && (seen.isEmpty || seen.last != token)) seen.add(token);
    }
    return seen;
  }

  Future<void> setting(WidgetTester tester, String option, {String? shotName}) async {
    await tester.tap(find.byTooltip('Okuma ayarları'));
    await waitFor(tester, find.text(option));
    await wait(tester, const Duration(milliseconds: 600));
    await tester.tap(find.text(option));
    await wait(tester, const Duration(milliseconds: 600));
    if (shotName != null) await shot(tester, shotName);
    await tester.tapAt(const Offset(40, 80));
    await wait(tester, const Duration(milliseconds: 600));
  }

  testWidgets('a story is read aloud and can be explored', (tester) async {
    late JustAudioClipPlayer words;
    await tester.pumpWidget(
      TrialApp(
        createEngine: () => JustAudioEngine(volume: 0),
        createClipPlayer: () => words = JustAudioClipPlayer(volume: 0),
      ),
    );
    await waitFor(tester, find.text('The Wrong Bus'));
    await shot(tester, '01-liste');

    await tester.tap(find.text('The Wrong Bus'));
    await waitFor(tester, find.byTooltip('Oynat'));
    await waitFor(tester, find.text('Yanlış Otobüs'));
    final loading = Stopwatch()..start();
    while (controllerOf(tester).phase == ReaderPhase.loading && loading.elapsed.inSeconds < 20) {
      await wait(tester, const Duration(milliseconds: 100));
    }
    expect(controllerOf(tester).phase, ReaderPhase.paused);
    await shot(tester, '02-beyaz');

    // The marker moves word by word, stops after the sentence and goes on.
    await tester.tap(find.byTooltip('Oynat'));
    final seen = await follow(tester, const Duration(seconds: 7));
    final positions = [for (final ref in seen) ref.sentence * 100 + ref.token];
    expect(positions, orderedEquals([...positions]..sort()), reason: 'the marker went backwards: $seen');
    expect(seen.where((ref) => ref.sentence == 0).length, greaterThanOrEqualTo(4), reason: '$seen');
    expect(seen.any((ref) => ref.sentence >= 1), isTrue, reason: '$seen');
    await shot(tester, '03-okurken');

    await tester.tap(find.byTooltip('Duraklat'));
    await wait(tester, const Duration(milliseconds: 500));
    await tester.tapAt(wordCentre(tester, 1, 3));
    await waitFor(tester, find.byType(WordBubble));
    await shot(tester, '04-balon');

    // A word sounds from its own recording, twice in a row, and ends by itself.
    final clip = controllerOf(tester).story!.sentences[1].tokens[3].clip;
    for (var time = 1; time <= 2; time++) {
      final playing = Stopwatch()..start();
      Duration? endedAfter;
      final ending = words.ended.listen((_) => endedAfter ??= playing.elapsed);
      await tester.tap(find.byTooltip('Kelimeyi dinle'));
      await wait(tester, const Duration(seconds: 3));
      await ending.cancel();
      debugPrint('word clip $time of ${clip.to - clip.from} ended after $endedAfter');
      expect(endedAfter, isNotNull, reason: 'time $time: the clip did not end by itself');
      expect(endedAfter, greaterThan((clip.to - clip.from) * 0.9), reason: 'time $time: the clip was cut short');
      expect(controllerOf(tester).phase, ReaderPhase.paused, reason: 'the story stays where it is');
    }

    await setting(tester, 'Saman', shotName: '05-ayarlar-saman');
    await shot(tester, '06-saman');
    await setting(tester, 'Gece');
    await tester.tap(find.byTooltip('Oynat'));
    await follow(tester, const Duration(seconds: 2));
    await shot(tester, '07-gece');

    // Another voice carries on from the same sentence.
    final sentence = controllerOf(tester).currentSentence;
    final before = controllerOf(tester).story!.sentences[sentence].startMs;
    await setting(tester, 'Erkek');
    await wait(tester, const Duration(seconds: 1));
    expect(controllerOf(tester).story!.sentences[sentence].startMs, isNot(before));
    expect(controllerOf(tester).currentSentence, greaterThanOrEqualTo(sentence));
    expect(controllerOf(tester).isRunning, isTrue);
    final more = await follow(tester, const Duration(seconds: 3));
    expect(more.length, greaterThan(2), reason: 'the new voice does not move the marker');

    await tester.tap(find.byTooltip('Duraklat'));
    await setting(tester, 'Beyaz');
    await tester.longPressAt(wordCentre(tester, controllerOf(tester).currentSentence, 0));
    await waitFor(tester, find.text('Cümleyi dinle'));
    await shot(tester, '08-cumle');
    await tester.tapAt(const Offset(40, 80));
    await wait(tester, const Duration(milliseconds: 600));

    // The second story is a level up: translations open on tap.
    await tester.tap(find.byTooltip('Kapat'));
    await waitFor(tester, find.text('The Missing Keys'));
    await tester.tap(find.text('The Missing Keys'));
    await waitFor(tester, find.text('Dokununca'));
    await wait(tester, const Duration(seconds: 1));
    await tester.tapAt(wordCentre(tester, 0, 3));
    await waitFor(tester, find.byType(WordBubble));
    await shot(tester, '09-obek');
  });
}
