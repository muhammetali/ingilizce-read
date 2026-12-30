import 'dart:io';

import 'package:design_system/design_system.dart' show StoryRow;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:litline/app/app.dart';
import 'package:litline/app/start.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/content/catalog_sync.dart';
import 'package:litline/core/content/stored_stories.dart';
import 'package:litline/core/device/players.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:reader/reader.dart';

import 'support.dart';

/// Runs on an Android emulator that does not have the app yet, against the local server (`make up`, `make
/// demo-content`). Takes all the room that is left on it and looks what the app does: it says so, a story that is there
/// can still be read, and everything works again when there is room.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('the app on a full phone', (tester) async {
    final isEmulator = Platform.isAndroid && _run('getprop', ['ro.boot.qemu']).stdout.toString().trim() == '1';
    expect(isEmulator, isTrue, reason: 'never fill a real phone, or the disk of the computer behind a simulator');

    final container = containerFrom(
      (overrides) => ProviderContainer(
        overrides: [
          envProvider.overrideWithValue(Env.ofThisBuild()),
          audioEngineProvider.overrideWithValue(() => JustAudioEngine(volume: 0)),
          ...overrides,
        ],
      ),
    );
    addTearDown(container.dispose);
    await prepare(container);
    expect(await container.read(catalogSyncProvider.future), isNull);
    await container.read(eventLogProvider).append(const OnboardingCompleted(level: 'A1', dailyGoalMinutes: 10));
    // Those that travel inside the app.
    await container.read(storedStoriesProvider).removeAll();
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AppRoot()));
    await waitFor(tester, find.byType(StoryRow));
    final story = find.byType(StoryRow).first;

    final filling = Directory('${(await getTemporaryDirectory()).path}/filling');
    void makeRoom() => filling.existsSync() ? filling.deleteSync(recursive: true) : null;
    addTearDown(makeRoom);
    final store = container.read(preferencesStoreProvider);
    // More than fits into the pages that the database has.
    final long = 'x' * 100000;

    _fill(filling);
    await expectLater(store.choose(Choice.voice, long), throwsA(isA<StorageFailure>()));
    await tester.tap(story);
    await waitFor(tester, find.text('Hikâye indirilemedi. Telefonda yer aç.'));

    makeRoom();
    await store.choose(Choice.voice, long);
    await store.choose(Choice.voice, null);
    await tester.pump(const Duration(seconds: 4));
    await tester.tap(story);
    await waitFor(tester, find.byType(ReaderView));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Kapat'));
    await tester.pumpAndSettle();

    _fill(filling);
    await tester.tap(story);
    await waitFor(tester, find.byType(ReaderView));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Oynat'));
    final seen = await follow(tester, const Duration(seconds: 7));
    expect(seen.map((word) => word.sentence).toSet(), hasLength(greaterThan(1)), reason: '$seen');
  });
}

ProcessResult _run(String program, List<String> arguments) => Process.runSync(program, arguments);

/// Takes the room in pieces, each as large as it can be, down to a single page.
void _fill(Directory folder) {
  folder.createSync();
  var count = 0;
  for (var size = 1 << 34; size >= 4096; size ~/= 2) {
    var fits = true;
    while (fits) {
      final piece = File('${folder.path}/${count++}');
      fits = _run('fallocate', ['-l', '$size', piece.path]).exitCode == 0;
      if (!fits && piece.existsSync()) piece.deleteSync();
    }
  }
}
