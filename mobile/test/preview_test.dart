import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/app/paths.dart';
import 'package:litline/app/router.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/database/database.dart' hide StoryRow;
import 'package:litline/core/network/failures.dart';
import 'package:litline/core/progress/reader_profile.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/features/library/presentation/library_screen.dart';
import 'package:litline/features/preview/application/preview.dart';
import 'package:litline/features/preview/application/preview_token.dart';
import 'package:litline/features/reader/presentation/reader_screen.dart';
import 'package:litline/features/settings/presentation/about_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/fake_content.dart';
import 'support/phone.dart';
import 'support/screens.dart';

const good = 'a-good-token';

void main() {
  late FakeContent content;
  late MemoryFiles files;
  late MemoryFiles previewFiles;
  late MemoryToken token;

  setUp(() {
    // Three stories wait for their review, one of them because it is being corrected: it is published already.
    content = FakeContent();
    content
      ..review(content.stories(3, title: 'Under Review'), token: good)
      ..publish(content.stories(1));
    files = MemoryFiles();
    previewFiles = MemoryFiles();
    token = MemoryToken();
  });

  Future<ProviderContainer> openAbout(WidgetTester tester, {AppEnvironment environment = AppEnvironment.dev}) async {
    final container = await openApp(
      tester,
      content,
      files: files,
      previewFiles: previewFiles,
      token: token,
      environment: environment,
    );
    final brought = container.read(storyOpenerProvider).bring('story-1');
    await tester.pumpAndSettle();
    await brought;
    unawaited(container.read(routerProvider).push(Paths.about));
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> openSheet(WidgetTester tester) async {
    final row = find.widgetWithText(SettingTile, 'Önizleme kipi');
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  /// Opens the preview and gives back what it works with.
  Future<ProviderContainer> enter(WidgetTester tester, ProviderContainer app, {String? typed = good}) async {
    await openSheet(tester);
    if (typed != null) await tester.enterText(find.byType(TextField), typed);
    await tester.tap(find.text('Önizlemeyi aç'));
    await tester.pumpAndSettle();
    // Read into a variable: returned at once, the type of an async function would become the one that is read.
    final preview = app.read(previewProvider);
    return preview!;
  }

  /// High enough for the whole library.
  void onAHighScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(2400, 3600);
    addTearDown(tester.view.reset);
  }

  /// Everything that [container] has written down, as text: not every row can be compared.
  Future<List<String>> written(ProviderContainer container) async {
    final database = container.read(databaseProvider);
    final rows = [
      ...await database.select(database.events).get(),
      ...await database.select(database.storyProgress).get(),
      ...await database.select(database.lexemeState).get(),
      ...await database.select(database.dailyActivity).get(),
      ...await database.select(database.settings).get(),
      ...await database.select(database.stories).get(),
      ...await database.select(database.downloads).get(),
    ];
    return [for (final row in rows) '$row'];
  }

  group('the way in', () {
    testWidgets('shows in the shops only after seven touches of the version', (tester) async {
      await openAbout(tester, environment: AppEnvironment.prod);
      for (var touch = 1; touch <= AboutScreen.touches; touch++) {
        expect(find.text('Önizleme kipi'), findsNothing);
        await tester.tap(find.text('Sürüm 1.2.3 (7)'));
        await tester.pump();
      }
      expect(find.text('Önizleme kipi'), findsOneWidget);
    });

    testWidgets('is always there while the app is being made', (tester) async {
      await openAbout(tester);
      expect(find.text('Önizleme kipi'), findsOneWidget);
    });

    testWidgets('is closed to a wrong token, which is not remembered', (tester) async {
      final app = await openAbout(tester);
      await openSheet(tester);
      await tester.enterText(find.byType(TextField), 'wrong');
      await tester.tap(find.text('Önizlemeyi aç'));
      await tester.pumpAndSettle();
      expect(find.text('Jeton geçersiz. Yönetim panelinden yenisini al.'), findsOneWidget);
      expect(app.read(previewProvider), isNull);
      expect(token.token, isNull);

      // The next try is a good one, pasted with what stood around it.
      await tester.enterText(find.byType(TextField), ' $good\n');
      await tester.tap(find.text('Önizlemeyi aç'));
      await tester.pumpAndSettle();
      expect(app.read(previewProvider), isNotNull);
      expect(token.token, good);
    });

    testWidgets('says that there is no connection', (tester) async {
      final app = await openAbout(tester);
      content.broken = DioExceptionType.connectionError;
      await openSheet(tester);
      await tester.enterText(find.byType(TextField), good);
      await tester.tap(find.text('Önizlemeyi aç'));
      await tester.pumpAndSettle();
      expect(find.text('Sunucuya ulaşılamadı. Bağlantını denetleyip yeniden dene.'), findsOneWidget);
      expect(app.read(previewProvider), isNull);
    });

    testWidgets('knows the token of the last time and does not show it', (tester) async {
      token.token = good;
      final app = await openAbout(tester);
      await enter(tester, app, typed: null);
      expect(app.read(previewProvider), isNotNull);
    });

    testWidgets('never shows the token', (tester) async {
      await openAbout(tester);
      await openSheet(tester);
      await tester.enterText(find.byType(TextField), good);
      await tester.pump();
      final field = tester.widget<EditableText>(find.byType(EditableText));
      expect((field.obscureText, field.enableSuggestions, field.autocorrect), (true, false, false));
    });

    testWidgets('opens as well when the phone cannot remember the token', (tester) async {
      token.broken = true;
      final app = await openAbout(tester);
      await enter(tester, app);
      expect(app.read(previewProvider), isNotNull);
    });

    testWidgets('leads nowhere when the sheet was closed in the meantime', (tester) async {
      final app = await openAbout(tester);
      await openSheet(tester);
      await tester.enterText(find.byType(TextField), good);
      final answer = Completer<void>();
      content.hold = answer.future;
      await tester.tap(find.text('Önizlemeyi aç'));
      await pumpAFewTimes(tester);
      expect(content.waiting, 1);
      await tester.tapAt(const Offset(20, 20));
      await pumpAFewTimes(tester);
      expect(find.byType(TextField), findsNothing);
      answer.complete();
      await tester.pumpAndSettle();
      expect(app.read(previewProvider), isNull);
      expect(find.byType(AboutScreen), findsOneWidget);
    });
  });

  group('the preview', () {
    testWidgets('has the stories under review, and says what it is', (tester) async {
      onAHighScreen(tester);
      final app = await openAbout(tester);
      await enter(tester, app);
      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(find.text('Önizleme kipi'), findsOneWidget);
      final titles = tester.widgetList<StoryRow>(find.byType(StoryRow)).map((row) => row.title);
      // The first one stands at the top as well.
      expect(titles, List.filled(4, 'Under Review'));
    });

    testWidgets('gives the published catalog back when it is closed', (tester) async {
      final app = await openAbout(tester);
      await enter(tester, app);
      await tester.tap(find.text('Kapat'));
      await tester.pumpAndSettle();
      expect(app.read(previewProvider), isNull);
      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(find.text('Önizleme kipi'), findsNothing);
      expect(tester.widgetList<StoryRow>(find.byType(StoryRow)).map((row) => row.title), everyElement('The Wrong Bus'));
    });

    testWidgets('opens a story that is not published, and nothing of it stays on the phone', (tester) async {
      onAHighScreen(tester);
      final app = await openAbout(tester);
      final before = (await written(app), files.contents.keys.toSet());
      expect(before.$2, isNotEmpty);
      final preview = await enter(tester, app);
      await tester.tap(find.byType(StoryRow).last);
      await pumpAFewTimes(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(ReaderScreen), findsOneWidget);
      expect(previewFiles.contents.keys, [endsWith('.m4a'), endsWith('.m4a')]);
      final reached = preview.read(databaseProvider);
      expect((await reached.select(reached.storyProgress).getSingle()).storyId, 'story-3');

      preview.read(routerProvider).go(Paths.library);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kapat'));
      await tester.pumpAndSettle();
      expect(await written(app), before.$1);
      expect(files.contents.keys.toSet(), before.$2);
      expect(previewFiles.contents, isEmpty);
    });

    testWidgets('looks as the reader has set the app, and changes nothing there', (tester) async {
      final app = await openAbout(tester);
      await app.read(preferencesStoreProvider).choose(Choice.theme, PaperTheme.night);
      await tester.pumpAndSettle();
      final preview = await enter(tester, app);
      Color paper() => Theme.of(tester.element(find.byType(LibraryScreen))).scaffoldBackgroundColor;
      expect(paper(), AppColors.night.paper);
      expect(preview.read(readerProfileProvider), app.read(readerProfileProvider));
      await preview.read(preferencesStoreProvider).choose(Choice.theme, PaperTheme.straw);
      await tester.pumpAndSettle();
      expect(paper(), AppColors.straw.paper);
      await tester.tap(find.text('Kapat'));
      await tester.pumpAndSettle();
      expect(paper(), AppColors.night.paper);
    });

    testWidgets('does not lead into itself', (tester) async {
      final app = await openAbout(tester);
      final preview = await enter(tester, app);
      unawaited(preview.read(routerProvider).push(Paths.about));
      await tester.pumpAndSettle();
      expect(find.byType(AboutScreen), findsOneWidget);
      expect(find.text('Önizleme kipi'), findsNothing);
    });

    testWidgets('has a story as it is now, not as it was when the catalog was read', (tester) async {
      final app = await openAbout(tester);
      final preview = await enter(tester, app);
      final opener = preview.read(storyOpenerProvider);
      Future<String> titleNow() async {
        final opened = opener.open('story-2');
        await tester.pumpAndSettle();
        return (await opened).story.title;
      }

      expect(await titleNow(), 'Under Review');
      content.review(content.stories(3, title: 'Reviewed'), token: good);
      expect(await titleNow(), 'Reviewed');
    });
  });

  group('the safe place of the phone', () {
    const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    TestWidgetsFlutterBinding.ensureInitialized();

    void phone(Future<Object?> Function(MethodCall call) answer) {
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, answer);
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }

    test('gives back what it was given', () async {
      final kept = <Object?, Object?>{};
      phone((call) async {
        final {'key': key} = call.arguments as Map<Object?, Object?>;
        if (call.method == 'write') kept[key] = (call.arguments as Map<Object?, Object?>)['value'];
        return call.method == 'read' ? kept[key] : null;
      });
      expect(await const KeychainToken().read(), isNull);
      await const KeychainToken().write(good);
      expect(await const KeychainToken().read(), good);
    });

    test('says nothing of the token when it fails', () async {
      phone((call) async => throw PlatformException(code: 'x', message: 'could not keep $good'));
      await expectLater(
        const KeychainToken().write(good),
        throwsA(isA<StorageFailure>().having((failure) => '$failure', 'its text', isNot(contains(good)))),
      );
    });
  });

  group('good screens:', () {
    testOnPhones('the way in', (tester) async {
      final container = await openAbout(tester);
      await openSheet(tester);
      await expectGoodScreen(tester, container, 'preview_entry');
      await tester.enterText(find.byType(TextField), 'wrong');
      await tester.tap(find.text('Önizlemeyi aç'));
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'preview_wrong');
    });

    testOnPhones('the library of the preview', (tester) async {
      final app = await openAbout(tester);
      final preview = await enter(tester, app);
      await expectGoodScreen(tester, preview, 'preview_library');
    });
  });
}
