import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader/reader.dart';
import 'package:reader/testing.dart';

/// The players and the screen of a phone, without sound or light.
class FakeDevice {
  /// One for each story that was opened.
  final engines = <FakeAudioEngine>[];
  final clipPlayers = <FakeClipPlayer>[];

  /// Whether the players of short recordings cannot open their files.
  bool failToLoadClips = false;

  /// What the app asked of the screen, one after the other.
  final stayOn = <bool>[];

  FakeAudioEngine get engine => engines.last;
  FakeClipPlayer get words => clipPlayers.last;

  AudioEngine makeEngine() {
    engines.add(FakeAudioEngine());
    return engine;
  }

  ClipPlayer makeClipPlayer() {
    clipPlayers.add(FakeClipPlayer()..failToLoad = failToLoadClips);
    return words;
  }

  Future<void> light({required bool stayOn}) async => this.stayOn.add(stayOn);
}

ReaderController readerOf(WidgetTester tester) => tester.widget<ReaderView>(find.byType(ReaderView)).controller;

/// The middle of a word on the screen. [last] for the sheet of a sentence, which lies over the page.
Offset wordAt(WidgetTester tester, int sentence, int token, {bool last = false}) {
  final read = readerOf(tester).story!.sentences[sentence];
  final texts = find.byWidgetPredicate((widget) => widget is RichText && widget.text.toPlainText() == read.text);
  final paragraph = tester.renderObject<RenderParagraph>(last ? texts.last : texts.first);
  final word = read.tokens[token];
  final box = paragraph.getBoxesForSelection(TextSelection(baseOffset: word.start, extentOffset: word.end)).first;
  return paragraph.localToGlobal(box.toRect().center);
}

/// Lets the sound reach [milliseconds].
Future<void> hear(WidgetTester tester, FakeDevice device, int milliseconds) async {
  device.engine.at = Duration(milliseconds: milliseconds);
  await tester.pump();
  await tester.pump();
}

/// Hears a whole story of two sentences, without its pauses.
Future<void> hearAll(WidgetTester tester, FakeDevice device) async {
  await tester.tap(find.byTooltip('Oynat'));
  await tester.pump();
  await hear(tester, device, 2100);
  await tester.pump(const Duration(seconds: 1));
  await hear(tester, device, 5200);
}
