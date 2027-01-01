import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:api_client/api_client.dart';
import 'package:design_system/design_system.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/app/paths.dart';
import 'package:litline/app/router.dart';
import 'package:litline/app/start.dart';
import 'package:litline/app/update_screen.dart';
import 'package:litline/core/config/remote_config.dart';
import 'package:litline/core/content/stored_stories.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/database/database.dart' hide StoryRow;
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/progress/reader_profile.dart';
import 'package:litline/core/reminders/clock_time.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/features/library/presentation/library_screen.dart';
import 'package:litline/features/settings/presentation/downloads_sheet.dart';
import 'package:litline/features/settings/presentation/settings_screen.dart';
import 'package:litline/l10n/generated/app_localizations_tr.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/device.dart';
import 'support/fake_content.dart';
import 'support/phone.dart';
import 'support/screens.dart';

void main() {
  late FakeContent content;
  late MemoryFiles files;
  setUp(() {
    content = FakeContent();
    files = MemoryFiles();
  });

  Future<ProviderContainer> openSettings(WidgetTester tester, {int stories = 0, Disk? disk, FakeDevice? device}) async {
    content.publish(content.stories(2));
    final container = await openApp(tester, content, files: files, disk: disk, device: device);
    for (var number = 1; number <= stories; number++) {
      final brought = container.read(storyOpenerProvider).bring('story-$number');
      await tester.pumpAndSettle();
      await brought;
    }
    await tester.tap(find.descendant(of: tabs, matching: find.text('İlerleme')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ayarlar'));
    await tester.pumpAndSettle();
    return container;
  }

  /// The settings of a phone whose database has lost [table] before the app started.
  Future<void> openSettingsWithout(WidgetTester tester, String table) async {
    final container = appContainer(content..publish(content.stories(2)), files: files);
    await welcome(container);
    await prepare(container);
    await container.read(databaseProvider).customStatement('DROP TABLE $table');
    await tester.pumpWidget(appIn(container));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: tabs, matching: find.text('İlerleme')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ayarlar'));
    await tester.pumpAndSettle();
  }

  SettingTile row(WidgetTester tester, String title) =>
      tester.widget<SettingTile>(find.ancestor(of: find.text(title), matching: find.byType(SettingTile)));

  /// The licences lie in files of the app, which a test reads in real time.
  Future<void> readLicenses(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 100 && find.byType(Spinner).evaluate().isNotEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  group('the settings', () {
    testWidgets('the privacy policy opens in the browser of the phone', (tester) async {
      final device = FakeDevice();
      await openSettings(tester, device: device);
      final policy = find.text('Gizlilik politikası');
      await tester.scrollUntilVisible(policy, 100);
      await tester.tap(policy);
      await tester.pumpAndSettle();
      expect(device.webPages, [Uri.parse('http://site.test/gizlilik')]);

      device.hasBrowser = false;
      await tester.tap(policy);
      await tester.pumpAndSettle();
      expect(find.text('Sayfa açılamadı. Tarayıcında aç: site.test/gizlilik'), findsOneWidget);
    });

    testWidgets('are opened from the progress and lead back there', (tester) async {
      await openSettings(tester);
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(tabs, findsNothing);
      await tester.tap(find.byTooltip('Geri'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsNothing);
      expect(find.text('İlerleme'), findsNWidgets(2));
    });

    testWidgets('change the level', (tester) async {
      final container = await openSettings(tester);
      expect(row(tester, 'Seviye').value, 'A1');
      await tester.tap(find.text('Seviye'));
      await tester.pumpAndSettle();
      expect(find.byType(SelectBox), findsWidgets);
      await tester.tap(find.byType(SelectBox).last);
      await tester.pumpAndSettle();
      expect(row(tester, 'Seviye').value, container.read(readerProfileProvider).level);
    });

    testWidgets('say why there is no level to choose when the levels cannot be read', (tester) async {
      await openSettingsWithout(tester, 'levels');
      await tester.tap(find.text('Seviye'));
      await tester.pumpAndSettle();
      expect(find.byType(SelectBox), findsNothing);
      expect(find.text('Uygulamayı kapatıp yeniden aç.'), findsOneWidget);
    });

    testWidgets('say why there is no level to choose on a phone without a catalog, and ask again', (tester) async {
      content.broken = DioExceptionType.connectionError;
      await openApp(tester, content, files: files);
      await tester.tap(find.descendant(of: tabs, matching: find.text('İlerleme')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Ayarlar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Seviye'));
      await tester.pumpAndSettle();
      final sheet = find.byType(BottomSheet);
      expect(find.descendant(of: sheet, matching: find.text('Hikâyeler yüklenemedi')), findsOneWidget);
      content
        ..broken = null
        ..publish(content.stories(2));
      await tester.tap(find.descendant(of: sheet, matching: find.text('Yeniden dene')));
      await tester.pumpAndSettle();
      expect(find.descendant(of: sheet, matching: find.byType(SelectBox)), findsWidgets);
    });

    testWidgets('change the daily goal', (tester) async {
      final container = await openSettings(tester);
      expect(row(tester, 'Günlük hedef').value, '10 dakika');
      await tester.tap(find.text('Günlük hedef'));
      await tester.pumpAndSettle();
      expect(tester.widgetList<SelectBox>(find.byType(SelectBox)).map((box) => box.selected), [
        false,
        true,
        false,
        false,
      ]);
      await tester.tap(find.text('20 dakika'));
      await tester.pumpAndSettle();
      expect(row(tester, 'Günlük hedef').value, '20 dakika');
      expect(container.read(readerProfileProvider), const ReaderProfile(level: 'A1', dailyGoalMinutes: 20));
    });

    testWidgets('write nothing down when the same goal is chosen again', (tester) async {
      final container = await openSettings(tester);
      final database = container.read(databaseProvider);
      final before = (await database.select(database.events).get()).length;
      await tester.tap(find.text('Günlük hedef'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(SelectBox).at(1));
      await tester.pumpAndSettle();
      expect(await database.select(database.events).get(), hasLength(before));
    });

    group('of the reminder', () {
      late FakeDevice device;
      setUp(() => device = FakeDevice());

      SegmentedChoice<bool> choice(WidgetTester tester) =>
          tester.widget<SegmentedChoice<bool>>(find.byType(SegmentedChoice<bool>));

      Finder option(String text) => find.descendant(of: find.byType(SegmentedChoice<bool>), matching: find.text(text));

      Future<void> openReminder(WidgetTester tester, {Disk? disk}) async {
        await openSettings(tester, device: device, disk: disk);
        expect(row(tester, 'Hatırlatma').value, 'Kapalı');
        await tester.tap(find.text('Hatırlatma'));
        await tester.pumpAndSettle();
        expect(device.notifications.timesAsked, 0);
        expect(find.text('Saat'), findsNothing);
      }

      testWidgets('ask for the permission when it is turned on, and not before', (tester) async {
        await openReminder(tester);
        await tester.tap(option('Açık'));
        await tester.pumpAndSettle();
        expect(device.notifications.timesAsked, 1);
        expect(choice(tester).value, isTrue);
        expect(row(tester, 'Hatırlatma').value, '20:00');
        expect(device.notifications.times, isNotEmpty);
        await tester.tap(option('Kapalı'));
        await tester.pumpAndSettle();
        expect(row(tester, 'Hatırlatma').value, 'Kapalı');
        expect(device.notifications.times, isEmpty);
      });

      testWidgets('change its time', (tester) async {
        await openReminder(tester);
        await tester.tap(option('Açık'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('07:00'));
        await tester.pumpAndSettle();
        expect(tester.widget<SegmentedChoice<ClockTime>>(find.byType(SegmentedChoice<ClockTime>)).value, '07:00');
        expect(row(tester, 'Hatırlatma').value, '07:00');
        expect(device.notifications.times.map((time) => (time.hour, time.minute)).toSet(), {(7, 0)});
      });

      testWidgets('say where to allow it when the reader has refused', (tester) async {
        device.notifications.agrees = false;
        await openReminder(tester);
        await tester.tap(option('Açık'));
        await tester.pumpAndSettle();
        expect(choice(tester).value, isFalse);
        expect(row(tester, 'Hatırlatma').value, 'Kapalı');
        expect(find.text('Bildirim izni kapalı. Telefon ayarlarından açabilirsin.'), findsOneWidget);
        await tester.tap(option('Kapalı'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Bildirim izni'), findsNothing);
      });

      testWidgets('say so when the choice cannot be kept', (tester) async {
        final disk = Disk();
        await openReminder(tester, disk: disk);
        disk.full = true;
        await tester.tap(option('Açık'));
        await tester.pumpAndSettle();
        expect(find.text('Kaydedilemedi. Yeniden dene.'), findsOneWidget);
        expect(choice(tester).value, isFalse);
      });
    });

    testWidgets('open the settings of reading', (tester) async {
      await openSettings(tester);
      await tester.tap(find.text('Okuma ayarları'));
      await tester.pumpAndSettle();
      expect(find.text('Yazı boyutu'), findsOneWidget);
    });

    testWidgets('of reading say when they cannot be kept', (tester) async {
      final disk = Disk();
      final container = await openSettings(tester, disk: disk);
      await tester.tap(find.text('Okuma ayarları'));
      await tester.pumpAndSettle();
      disk.full = true;
      await tester.tap(find.text('Gece'));
      await tester.pumpAndSettle();
      expect(find.text('Kaydedilemedi. Yeniden dene.'), findsOneWidget);
      expect(container.read(preferencesProvider).theme, isNull);
      disk.full = false;
      await tester.tap(find.text('Gece'));
      await tester.pumpAndSettle();
      expect(find.text('Kaydedilemedi. Yeniden dene.'), findsNothing);
      expect(container.read(preferencesProvider).theme, PaperTheme.night);
    });
  });

  group('the stories on the phone', () {
    testWidgets('are thrown away only when the reader agrees, and the progress stays', (tester) async {
      final container = await openSettings(tester, stories: 2);
      await container
          .read(eventLogProvider)
          .append(const StoryCompleted('story-1', mode: ReadingMode.listen, seconds: 9));
      await tester.pumpAndSettle();
      expect(row(tester, 'İndirilenler').value, '1 MB');

      Future<void> askToRemove() async {
        await tester.tap(find.text('İndirilenler'));
        await tester.pumpAndSettle();
        expect(find.text('2 hikâye, 1 MB'), findsOneWidget);
        await tester.tap(find.text('Hepsini sil'));
        await tester.pumpAndSettle();
        expect(find.text('İndirilen hikâyeler silinsin mi?'), findsOneWidget);
        expect(find.text('İlerlemen silinmez.'), findsOneWidget);
      }

      await askToRemove();
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(files.contents, isNotEmpty);

      await askToRemove();
      await tester.tap(find.text('Sil'));
      await tester.pumpAndSettle();
      expect(files.contents, isEmpty);
      expect(row(tester, 'İndirilenler').value, '0 MB');
      final database = container.read(databaseProvider);
      expect((await database.select(database.storyProgress).getSingle()).completedCount, 1);
      expect(await database.select(database.stories).get(), hasLength(2), reason: 'they can be fetched again');
    });

    testWidgets('that are not there cannot be thrown away', (tester) async {
      await openSettings(tester);
      await tester.tap(find.text('İndirilenler'));
      await tester.pumpAndSettle();
      expect(find.text('İndirilmiş hikâye yok.'), findsOneWidget);
      expect(find.text('Hepsini sil'), findsNothing);
    });

    testWidgets('that cannot be counted are not said to be none', (tester) async {
      await openSettingsWithout(tester, 'downloads');
      expect(row(tester, 'İndirilenler').value, isNull);
      await tester.tap(find.text('İndirilenler'));
      await tester.pumpAndSettle();
      expect(find.text('İndirilmiş hikâye yok.'), findsNothing);
      expect(find.text('Hepsini sil'), findsNothing);
      expect(find.text('İndirilenler okunamadı. Uygulamayı kapatıp yeniden aç.'), findsOneWidget);
    });

    test('are counted in whole megabytes, and none is none', () {
      final texts = AppLocalizationsTr();
      expect(downloadsSize(texts, const []), '0 MB');
      StoredStory of(int bytes) => _Stored(bytes);
      expect(downloadsSize(texts, [of(1)]), '1 MB');
      expect(downloadsSize(texts, [of(20000000), of(17000001)]), '38 MB');
    });
  });

  testWidgets('licences that cannot be read: the page says so', (tester) async {
    addTearDown(LicenseRegistry.reset);
    LicenseRegistry.addLicense(() => Stream.error(StateError('no')));
    final container = await openSettings(tester);
    unawaited(container.read(routerProvider).push(Paths.licenses));
    await readLicenses(tester);
    expect(find.text('Lisanslar açılamadı'), findsOneWidget);
  });

  testWidgets('about the app: its version, how the stories are made, and every licence', (tester) async {
    addTearDown(LicenseRegistry.reset);
    registerFontLicenses();
    await openSettings(tester);
    await tester.tap(find.text('Hakkında'));
    await tester.pumpAndSettle();
    expect(find.text('Sürüm 1.2.3 (7)'), findsOneWidget);
    expect(find.textContaining('yapay zekâ yardımıyla'), findsOneWidget);
    final packages = [
      for (final entry in (await tester.runAsync(() => LicenseRegistry.licenses.toList()))!) ...entry.packages,
    ];
    expect(packages, containsAll([AppFonts.english, AppFonts.ui]));
    await tester.tap(find.text('Açık kaynak lisansları'));
    await readLicenses(tester);
    // Not the page that comes with Flutter, which has another look and another voice.
    expect(find.byType(LicensePage), findsNothing);
    await tester.scrollUntilVisible(find.text(AppFonts.english), 400, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text(AppFonts.english));
    await tester.pumpAndSettle();
    expect(find.textContaining('SIL OPEN FONT LICENSE', skipOffstage: false), findsWidgets);
    await tester.tap(find.byTooltip('Geri').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Geri').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Geri'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('about the app: the word list is named as its makers ask, and as in NOTICE', (tester) async {
    await openSettings(tester);
    await tester.tap(find.text('Hakkında'));
    await tester.pumpAndSettle();
    final notice = File('../NOTICE').readAsStringSync();
    final list = RegExp(r'The CEFR-J Wordlist Version [\d.]+\.').stringMatch(notice)!;
    final address = RegExp(r'https://www\.cefr-j\.org/\S+').stringMatch(notice)!;
    expect(
      find.textContaining(RegExp('${RegExp.escape(list)}.*Yukio Tono.*${RegExp.escape(address)}')),
      findsOneWidget,
    );
    expect(find.textContaining('CEFR-J projesi bu uygulamayı resmî olarak onaylamaz'), findsOneWidget);
  });

  group('a version that is too old', () {
    void require(int build) => content.files[configPath] = utf8.encode(
      jsonEncode({...const RemoteConfig().toJson(), 'min_supported_build': build}),
    );

    /// The answer needs the clock of the test to go on.
    Future<void> ask(WidgetTester tester, ProviderContainer container) async {
      final asked = container.refresh(remoteConfigSyncProvider.future);
      await tester.pumpAndSettle();
      expect(await asked, isNull);
      await tester.pumpAndSettle();
    }

    testWidgets('shows only that it has to be updated, wherever the reader is', (tester) async {
      content.publish(content.stories(1));
      final container = await openApp(tester, content);
      unawaited(container.read(routerProvider).push(Paths.settings));
      await tester.pumpAndSettle();
      // The app of the tests is build 7.
      require(7);
      await ask(tester, container);
      expect(find.byType(UpdateScreen), findsNothing);

      require(8);
      await ask(tester, container);
      expect(find.byType(UpdateScreen), findsOneWidget);
      expect(find.byType(SettingsScreen), findsNothing);
      expect(find.text('Bu sürüm artık desteklenmiyor. Okumaya devam etmek için güncelle.'), findsOneWidget);
      container.read(routerProvider).go(Paths.library);
      await tester.pumpAndSettle();
      expect(find.byType(UpdateScreen), findsOneWidget);

      // The server takes it back.
      require(1);
      await ask(tester, container);
      expect(find.byType(LibraryScreen), findsOneWidget);
    });

    testWidgets('has one way out: the page of our site that leads to the shops', (tester) async {
      final device = FakeDevice();
      final container = await openApp(tester, content, device: device);
      await container.read(remoteConfigStoreProvider).save(const RemoteConfig(minSupportedBuild: 8));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(AppButton, 'Güncelle'));
      await tester.pumpAndSettle();
      expect(device.webPages, [Uri.parse('http://site.test/guncelle')]);

      device.hasBrowser = false;
      await tester.tap(find.widgetWithText(AppButton, 'Güncelle'));
      await tester.pumpAndSettle();
      expect(find.text('Sayfa açılamadı. Tarayıcında aç: site.test/guncelle'), findsOneWidget);
      expect(find.byType(UpdateScreen), findsOneWidget);
    });

    testWidgets('says so in its first picture after the next start', (tester) async {
      final container = appContainer(content);
      await welcome(container);
      await container.read(remoteConfigStoreProvider).save(const RemoteConfig(minSupportedBuild: 8));
      await prepare(container);
      await tester.pumpWidget(appIn(container));
      expect(find.byType(UpdateScreen), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byType(UpdateScreen), findsOneWidget);
    });
  });

  group('good screens:', () {
    testOnPhones('the settings and their sheets', (tester) async {
      final container = await openSettings(tester, stories: 1);
      await expectGoodScreen(tester, container, 'settings');
      await tester.tap(find.text('Günlük hedef'));
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'settings_goal');
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      await tester.tap(find.text('İndirilenler'));
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'settings_downloads');
    });

    testOnPhones('the sheet of the levels on a phone without a catalog', (tester) async {
      content.broken = DioExceptionType.connectionError;
      final container = await openApp(tester, content, files: files);
      await tester.tap(find.descendant(of: tabs, matching: find.text('İlerleme')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Ayarlar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Seviye'));
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'settings_level_missing');
    });

    testOnPhones('the reminder', (tester) async {
      final device = FakeDevice()..notifications.agrees = false;
      final container = await openSettings(tester, device: device);
      await tester.tap(find.text('Hatırlatma'));
      await tester.pumpAndSettle();
      final on = find.descendant(of: find.byType(SegmentedChoice<bool>), matching: find.text('Açık'));
      await tester.tap(on);
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'settings_reminder_blocked');
      device.notifications.agrees = true;
      await tester.tap(on);
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'settings_reminder');
    });

    testOnPhones('about the app', (tester) async {
      addTearDown(LicenseRegistry.reset);
      registerFontLicenses();
      final container = await openSettings(tester);
      await tester.scrollUntilVisible(find.text('Hakkında'), 100, scrollable: find.byType(Scrollable).last);
      // It can be there and still be below the edge.
      await tester.ensureVisible(find.text('Hakkında'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hakkında'));
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'about');
      await tester.scrollUntilVisible(
        find.text('Açık kaynak lisansları'),
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Açık kaynak lisansları'));
      await readLicenses(tester);
      await expectGoodScreen(tester, container, 'licenses');
      unawaited(container.read(routerProvider).push(Paths.toLicense(AppFonts.english)));
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'license');
    });

    testOnPhones('the update', (tester) async {
      final container = await openApp(tester, content);
      await container.read(remoteConfigStoreProvider).save(const RemoteConfig(minSupportedBuild: 8));
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'update');
    });
  });
}

class _Stored extends StoredStory {
  _Stored(this.bytes) : super(const []);

  @override
  final int bytes;
}
