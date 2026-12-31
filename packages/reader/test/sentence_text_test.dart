import 'dart:typed_data';

import 'package:design_system/design_system.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader/reader.dart';

import 'support.dart';

const sentence = ReaderSentence(
  index: 0,
  text: 'We get on.',
  startMs: 0,
  endMs: 900,
  tokens: [
    ReaderToken(index: 0, start: 0, end: 2, startMs: 0, endMs: 200, clip: noClip, lemma: 'we', pos: 'PRON'),
    ReaderToken(index: 1, start: 3, end: 6, startMs: 300, endMs: 500, clip: noClip, lemma: 'get', pos: 'VERB'),
    ReaderToken(index: 2, start: 7, end: 9, startMs: 600, endMs: 900, clip: noClip, lemma: 'on', pos: 'ADP'),
  ],
);

void main() {
  late ValueNotifier<TokenRef?> active;

  Future<Finder> pump(
    WidgetTester tester,
    Set<TokenRef> selected, {
    AppColors colors = AppColors.white,
    Color? letters,
    double? width,
  }) async {
    active = ValueNotifier<TokenRef?>(null);
    final selection = ValueNotifier(selected);
    addTearDown(active.dispose);
    addTearDown(selection.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              child: SentenceText(
                sentence: sentence,
                style: TextStyle(fontSize: 20, color: letters ?? colors.ink),
                markerColor: colors.markerLive(MarkerColor.yellow),
                onMarkerColor: colors.onMarker,
                activeToken: active,
                selection: selection,
              ),
            ),
          ),
        ),
      ),
    );
    return find.byType(SentenceText);
  }

  Future<void> read(WidgetTester tester, int word) async {
    active.value = TokenRef(0, word);
    await tester.pumpAndSettle();
  }

  /// Where the three words stand in the sentence.
  List<Rect> words(WidgetTester tester) {
    final state = tester.state<SentenceTextState>(find.byType(SentenceText));
    return [for (var word = 0; word < 3; word++) state.boxesOf(word).single];
  }

  /// Everything that the highlighter covers.
  Path strokes(WidgetTester tester) {
    final all = Path();
    expect(
      tester.renderObject(find.byType(SentenceText)),
      paints..everything((method, arguments) {
        if (method == #drawPath) all.addPath(arguments.first! as Path, Offset.zero);
        return true;
      }),
    );
    return all;
  }

  /// The colour of the picture of the sentence at a place in it.
  Future<Color Function(Offset)> pictureOf(WidgetTester tester) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.descendant(of: find.byType(SentenceText), matching: find.byType(RepaintBoundary)),
    );
    late int width;
    late ByteData bytes;
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      width = image.width;
      bytes = (await image.toByteData())!;
      image.dispose();
    });
    return (Offset at) {
      final start = (at.dy.floor() * width + at.dx.floor()) * 4;
      final [red, green, blue, alpha] = [for (var i = 0; i < 4; i++) bytes.getUint8(start + i)];
      return Color.fromARGB(alpha, red, green, blue);
    };
  }

  testWidgets('one chosen word gets one stroke', (tester) async {
    final painted = await pump(tester, {const TokenRef(0, 1)});
    expect(painted, paintsExactlyCountTimes(#drawPath, 1));
    final stroke = strokes(tester);
    expect([for (final word in words(tester)) stroke.contains(word.center)], [false, true, false]);
  });

  // Two overlapping strokes would darken where they meet on a see-through pen.
  testWidgets('neighbouring chosen words get one continuous stroke', (tester) async {
    final painted = await pump(tester, {const TokenRef(0, 1), const TokenRef(0, 2)});
    expect(painted, paintsExactlyCountTimes(#drawPath, 1));
    final [_, get, on] = words(tester);
    expect(strokes(tester).contains(Offset((get.right + on.left) / 2, get.center.dy)), isTrue);
  });

  testWidgets('words chosen apart are stroked apart', (tester) async {
    await pump(tester, {const TokenRef(0, 0), const TokenRef(0, 2)});
    final stroke = strokes(tester);
    expect([for (final word in words(tester)) stroke.contains(word.center)], [true, false, true]);
  });

  // The slanted ends of two strokes reach into the space between two words.
  testWidgets('the word that is read and a chosen word beside it are one shape, nowhere darker', (tester) async {
    final painted = await pump(tester, {const TokenRef(0, 2)}, colors: AppColors.straw);
    await read(tester, 1);
    expect(AppColors.straw.markerLive(MarkerColor.yellow).a, lessThan(1), reason: 'a see-through pen');
    expect(painted, paintsExactlyCountTimes(#drawPath, 1));
    final stroke = strokes(tester);
    expect([for (final word in words(tester)) stroke.contains(word.center)], [false, true, true]);
  });

  group('the letters on the highlighter', () {
    const night = AppColors.night;
    final pen = night.markerLive(MarkerColor.yellow);

    testWidgets('of the word that is read have the colour for it, and the others keep theirs', (tester) async {
      await pump(tester, const {}, colors: night);
      await read(tester, 1);
      final colorAt = await pictureOf(tester);
      final [we, get, on] = words(tester);
      // From its first letter to its last.
      for (final place in [get.center, get.centerLeft + const Offset(1, 0), get.centerRight - const Offset(1, 0)]) {
        expect(colorAt(place), night.onMarker);
      }
      expect(colorAt(get.centerLeft - const Offset(2, 0)), pen, reason: 'beside the word there is only the pen');
      expect(colorAt(we.center), night.ink);
      expect(colorAt(on.center), night.ink);
    });

    testWidgets('of a word that the reader chose have it too', (tester) async {
      await pump(tester, {const TokenRef(0, 2)}, colors: night);
      final colorAt = await pictureOf(tester);
      final [we, get, on] = words(tester);
      expect(colorAt(on.center), night.onMarker);
      expect([colorAt(we.center), colorAt(get.center)], [night.ink, night.ink]);
    });

    testWidgets('go along with a mark that moves on, letter by letter', (tester) async {
      await pump(tester, const {}, colors: night);
      await read(tester, 1);
      active.value = const TokenRef(0, 2);
      await tester.pump();
      await tester.pump(Motion.quick ~/ 4);
      final colorAt = await pictureOf(tester);
      final [_, get, on] = words(tester);
      // The mark is on the end of one word and on the beginning of the next.
      expect(colorAt(get.centerLeft + const Offset(1, 0)), night.ink);
      expect(colorAt(get.centerRight - const Offset(1, 0)), night.onMarker);
      expect(colorAt(on.centerLeft + const Offset(1, 0)), night.onMarker);
      expect(colorAt(on.centerRight - const Offset(1, 0)), night.ink);
      await tester.pumpAndSettle();
    });

    testWidgets('stand on the letters of the sentence, on whatever line the word is', (tester) async {
      await pump(tester, const {}, colors: night, width: 100);
      final [we, get, on] = words(tester);
      expect({we.top, get.top, on.top}, hasLength(3), reason: 'a line for each word');
      await read(tester, 2);
      final colorAt = await pictureOf(tester);
      for (final place in [on.center, on.centerLeft + const Offset(1, 0), on.centerRight - const Offset(1, 0)]) {
        expect(colorAt(place), night.onMarker);
      }
      expect([colorAt(we.center), colorAt(get.center)], [night.ink, night.ink]);
    });

    testWidgets('change with a mark that goes to another line: as much as there is of the mark', (tester) async {
      await pump(tester, const {}, colors: night, width: 100);
      await read(tester, 1);
      active.value = const TokenRef(0, 2);
      await tester.pump();
      await tester.pump(Motion.quick ~/ 4);
      final colorAt = await pictureOf(tester);
      final [_, get, on] = words(tester);
      final between = inExclusiveRange(night.onMarker.computeLuminance(), night.ink.computeLuminance());
      expect(colorAt(get.center).computeLuminance(), between);
      expect(colorAt(on.center).computeLuminance(), between);
      await tester.pumpAndSettle();
      expect((await pictureOf(tester))(on.center), night.onMarker);
    });

    testWidgets('are those of a sentence that is not read yet as well: a chosen word is easy to read', (tester) async {
      const day = AppColors.white;
      await pump(tester, {const TokenRef(0, 1)}, letters: day.pencil);
      final colorAt = await pictureOf(tester);
      final [we, get, _] = words(tester);
      expect(colorAt(get.center), day.onMarker);
      expect(colorAt(we.center), day.pencil);
    });

    // By day the letters of the sentence that is read have that colour anyway.
    testWidgets('are painted once where they have the colour for it already', (tester) async {
      final painted = await pump(tester, const {});
      await read(tester, 1);
      expect(painted, paintsExactlyCountTimes(#drawParagraph, 1));
    });

    testWidgets('are painted a second time only while a mark needs another colour', (tester) async {
      final painted = await pump(tester, const {}, colors: night);
      expect(painted, paintsExactlyCountTimes(#drawParagraph, 1), reason: 'nothing is marked');
      await read(tester, 1);
      expect(painted, paintsExactlyCountTimes(#drawParagraph, 2));
    });
  });

  testWidgets('a sentence that is only shown offers a screen reader nothing to do', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, const {});
    final said = tester.getSemantics(find.text(sentence.text, findRichText: true)).getSemanticsData();
    expect(said.hasAction(SemanticsAction.tap), isFalse);
    expect(said.hasAction(SemanticsAction.longPress), isFalse);
    semantics.dispose();
  });
}
