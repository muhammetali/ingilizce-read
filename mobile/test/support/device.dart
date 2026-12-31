import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/device/phone_notifications.dart';
import 'package:reader/reader.dart';
import 'package:reader/testing.dart';

import 'ads.dart';

/// The players, the screen, the notifications and the ads of a phone, without sound or light.
class FakeDevice {
  /// One for each story that was opened.
  final engines = <FakeAudioEngine>[];
  final clipPlayers = <FakeClipPlayer>[];

  /// Whether the players of short recordings cannot open their files.
  bool failToLoadClips = false;

  /// What the app asked of the screen, one after the other.
  final stayOn = <bool>[];

  final notifications = FakeNotifications();
  final ads = FakeAds();

  /// The pages it has opened in its browser, unless it has none.
  final webPages = <Uri>[];
  bool hasBrowser = true;

  Future<bool> openWebPage(Uri address) async {
    if (hasBrowser) webPages.add(address);
    return hasBrowser;
  }

  /// Whether it is on a connection that costs nothing.
  bool isOnWifi = false;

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

/// A phone that shows nothing, but knows what it would show.
class FakeNotifications implements PhoneNotifications {
  bool isAllowed = false;

  /// What the reader answers when the phone asks.
  bool agrees = true;
  int timesAsked = 0;

  /// How often the app has arranged the reminders.
  int arrangements = 0;
  List<DateTime> times = const [];
  String? text;
  String? name;

  /// While they are open, the phone does not say what it allows, or is not done with an arrangement.
  Completer<void>? answer;
  Completer<void>? work;

  /// Whether it cannot arrange anything.
  bool isBroken = false;

  @override
  Future<bool> areAllowed() async {
    await answer?.future;
    return isAllowed;
  }

  @override
  Future<void> ask() async {
    timesAsked++;
    isAllowed = agrees;
  }

  @override
  Future<void> showAt(List<DateTime> times, {required String text, required String name}) async {
    arrangements++;
    await work?.future;
    if (isBroken) throw StateError('no room for a notification');
    this.times = times;
    this.text = text;
    this.name = name;
  }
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
