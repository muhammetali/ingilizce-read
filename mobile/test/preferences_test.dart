import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/app/start.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/reminders/clock_time.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:reader/reader.dart';

import 'support/app.dart';
import 'support/fake_content.dart';

void main() {
  late ProviderContainer container;
  late PreferencesStore store;
  late AppDatabase database;
  setUp(() async {
    container = appContainer(FakeContent());
    await prepare(container);
    store = container.read(preferencesStoreProvider);
    database = container.read(databaseProvider);
  });

  Future<Preferences> preferences() async {
    await pumpEventQueue();
    return container.read(preferencesProvider);
  }

  Future<Map<String, String>> stored() async => {
    for (final row in await database.select(database.settings).get()) row.key: row.value,
  };

  test('without a choice the level decides how much help there is', () async {
    final chosen = await preferences();
    expect(
      [
        for (final level in ['A1', 'A2', 'B1', 'B2']) (chosen.translationFor(level), chosen.speedFor(level)),
      ],
      [
        (TranslationMode.shown, ReadingSpeed.calm),
        (TranslationMode.onTap, ReadingSpeed.calm),
        (TranslationMode.hidden, ReadingSpeed.normal),
        (TranslationMode.hidden, ReadingSpeed.normal),
      ],
    );
    // A level that this version of the app does not know is not one of beginners.
    expect((chosen.translationFor('C1'), chosen.speedFor('C1')), (TranslationMode.hidden, ReadingSpeed.normal));
    expect((chosen.theme, chosen.voice), (null, null));
    expect((chosen.marker, chosen.pause), (MarkerColor.yellow, PauseMode.oneSecond));
    expect(chosen.readingStep, AppText.defaultReadingStep);
    expect((chosen.wantsReminder, chosen.reminderTime), (false, '20:00'));
  });

  test('a choice holds for every level, until it is taken back', () async {
    await store.choose(Choice.speed, ReadingSpeed.slow);
    await store.choose(Choice.translation, TranslationMode.onTap);
    var chosen = await preferences();
    for (final level in ['A1', 'B2']) {
      expect((chosen.speedFor(level), chosen.translationFor(level)), (ReadingSpeed.slow, TranslationMode.onTap));
    }
    await store.choose(Choice.speed, null);
    chosen = await preferences();
    expect(chosen.speedFor('B2'), ReadingSpeed.normal);
  });

  test('every value comes back, under the names of the plan, which must never change', () async {
    Future<void> all<T extends Object>(Choice<T> choice, Map<String, T> values, T? Function(Preferences) read) async {
      for (final MapEntry(key: name, :value) in values.entries) {
        await store.choose(choice, value);
        expect(read(await preferences()), value);
        expect((await stored()).values, [name]);
      }
      await store.choose(choice, null);
      expect(await stored(), isEmpty);
    }

    await all(Choice.theme, {for (final value in PaperTheme.values) value.name: value}, (chosen) => chosen.theme);
    await all(Choice.marker, {for (final value in MarkerColor.values) value.name: value}, (chosen) => chosen.marker);
    await all(Choice.speed, {
      for (final value in ReadingSpeed.values) value.name: value,
    }, (chosen) => chosen.speedFor('A1'));
    await all(Choice.readingStep, {
      for (var step = 0; step < AppText.readingSteps.length; step++) '${step + 1}': step,
    }, (chosen) => chosen.readingStep);
    await all(Choice.translation, {
      'shown': TranslationMode.shown,
      'on_tap': TranslationMode.onTap,
      'hidden': TranslationMode.hidden,
    }, (chosen) => chosen.translationFor('A1'));
    await all(Choice.pause, {
      'none': PauseMode.none,
      'one_second': PauseMode.oneSecond,
      'two_seconds': PauseMode.twoSeconds,
      'tap': PauseMode.tap,
    }, (chosen) => chosen.pause);
    await all(Choice.reminder, {'true': true, 'false': false}, (chosen) => chosen.wantsReminder);
    await all(Choice.reminderTime, {'07:05': ClockTime(hour: 7, minute: 5)}, (chosen) => chosen.reminderTime);
    await all(Choice.voice, {'en-us-2': 'en-us-2'}, (chosen) => chosen.voice);
  });

  test('a value of a later version of the app counts as not chosen', () async {
    await database.into(database.settings).insert(SettingsCompanion.insert(key: 'theme', value: 'sepia'));
    expect((await preferences()).theme, isNull);
  });
}
