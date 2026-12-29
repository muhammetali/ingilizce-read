import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader/reader.dart';
import 'package:reader_app/main.dart';

/// Measures frame times on a device, in profile mode, with the long story:
///
///     python3 measure.py android|iphone <device>   (in spike/)
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized()
    ..framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  // A tap that lands nowhere must fail where it happens, not later.
  WidgetController.hitTestWarningShouldBeFatal = true;

  testWidgets('frames while reading and scrolling a long story', (tester) async {
    Future<void> wait(Duration time) => tester.pump(time);
    ReaderController controller() => tester.widget<ReaderView>(find.byType(ReaderView)).controller;

    await tester.pumpWidget(
      TrialApp(createEngine: () => JustAudioEngine(volume: 0), createClipPlayer: () => JustAudioClipPlayer(volume: 0)),
    );
    for (var i = 0; i < 100 && find.text('A Long Story').evaluate().isEmpty; i++) {
      await wait(const Duration(milliseconds: 100));
    }
    final opening = Stopwatch()..start();
    await tester.tap(find.text('A Long Story'));
    for (var i = 0; i < 200; i++) {
      await wait(const Duration(milliseconds: 50));
      if (find.byType(ReaderView).evaluate().isNotEmpty && controller().phase == ReaderPhase.paused) break;
    }
    expect(controller().phase, ReaderPhase.paused);
    final openMs = opening.elapsedMilliseconds;
    // A fast load can finish while the page is still sliding in.
    await wait(const Duration(seconds: 1));

    // The marker moving from word to word, with the page following.
    await tester.tap(find.byTooltip('Oynat'));
    await binding.watchPerformance(() => Future<void>.delayed(const Duration(seconds: 30)), reportKey: 'reading');
    expect(controller().finishedSentences, greaterThan(3), reason: 'the story must have moved on');

    // Jumping ahead makes the page travel.
    await binding.watchPerformance(() async {
      for (var i = 0; i < 15; i++) {
        await tester.tap(find.byTooltip('Sonraki cümle'));
        await wait(const Duration(milliseconds: 500));
      }
    }, reportKey: 'jumping');

    await tester.tap(find.byTooltip('Duraklat'));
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
