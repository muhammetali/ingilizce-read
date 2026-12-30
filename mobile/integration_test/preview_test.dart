import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:litline/app/app.dart';
import 'package:litline/app/paths.dart';
import 'package:litline/app/router.dart';
import 'package:litline/app/start.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/content/catalog_sync.dart';
import 'package:litline/core/content/content_files.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/device/players.dart';
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/features/preview/application/preview.dart';
import 'package:litline/features/preview/application/preview_token.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:reader/reader.dart';

import '../test/support/device.dart';
import 'support.dart';

/// Started by `make preview-test`, which lends it a token and a story under review: the token opens the preview, the
/// story is read there by the real player, without a sound, and nothing of it is left on the phone.
void main() {
  const token = String.fromEnvironment('PREVIEW_TOKEN');
  const storyId = String.fromEnvironment('PREVIEW_STORY');
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('a story under review opens in the preview', (tester) async {
    addTearDown(const FlutterSecureStorage().deleteAll);
    final app = containerFrom(
      (overrides) => ProviderContainer(
        overrides: [
          envProvider.overrideWithValue(Env.ofThisBuild()),
          audioEngineProvider.overrideWithValue(() => JustAudioEngine(volume: 0)),
          clipPlayerProvider.overrideWithValue(() => JustAudioClipPlayer(volume: 0)),
          ...overrides,
        ],
      ),
    );
    addTearDown(app.dispose);
    await prepare(app);
    await app.read(eventLogProvider).append(const OnboardingCompleted(level: 'A1', dailyGoalMinutes: 10));
    expect(await app.read(catalogSyncProvider.future), isNull);
    await tester.pumpWidget(UncontrolledProviderScope(container: app, child: const AppRoot()));
    await tester.pumpAndSettle();

    final database = app.read(databaseProvider);
    Future<(int, int, int)> kept() async => (
      (await database.select(database.events).get()).length,
      (await database.select(database.storyProgress).get()).length,
      (await app.read(contentFilesProvider).names()).length,
    );
    final before = await kept();

    unawaited(app.read(routerProvider).push(Paths.about));
    await waitFor(tester, find.text('Önizleme kipi'));
    await tester.tap(find.text('Önizleme kipi'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'wrong');
    await tester.tap(find.text('Önizlemeyi aç'));
    await waitFor(tester, find.text('Jeton geçersiz. Yönetim panelinden yenisini al.'));
    await tester.enterText(find.byType(TextField), token);
    await tester.tap(find.text('Önizlemeyi aç'));
    await waitFor(tester, find.text('Kapat'));
    await tester.pumpAndSettle();
    expect(await const KeychainToken().read(), token, reason: 'the safe place of the phone keeps it');

    final preview = app.read(previewProvider);
    unawaited(preview!.read(routerProvider).push(Paths.toReader(storyId)));
    await waitFor(tester, find.byType(ReaderView));
    final controller = readerOf(tester);
    for (var i = 0; i < 100 && controller.phase == ReaderPhase.loading; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(controller.phase, ReaderPhase.paused);
    await tester.tap(find.byTooltip('Oynat'));
    final seen = await follow(tester, const Duration(seconds: 4));
    expect(seen.length, greaterThan(3), reason: 'the marker does not follow the sound: $seen');
    final folder = Directory('${(await getTemporaryDirectory()).path}/preview');
    List<File> sounds() => folder.listSync(recursive: true).whereType<File>().toList();
    expect(sounds(), hasLength(2));

    await tester.tap(find.byTooltip('Kapat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kapat'));
    await tester.pumpAndSettle();
    expect(app.read(previewProvider), isNull);
    expect(await kept(), before);
    expect(sounds(), isEmpty);
  });
}
