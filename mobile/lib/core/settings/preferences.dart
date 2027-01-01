import 'package:design_system/design_system.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/database/database.dart';
import 'package:litline/core/database/query_provider.dart';
import 'package:litline/core/reminders/clock_time.dart';
import 'package:reader/reader.dart';

/// How fast the stories are played.
enum ReadingSpeed {
  slow(0.75),
  calm(0.85),
  normal(1);

  const ReadingSpeed(this.rate);
  final double rate;
}

/// One thing the reader can choose. The key and the names of the values are stored and never change.
class Choice<T extends Object> {
  const Choice._(this._key, this._names);

  final String _key;

  /// Null when any text will do.
  final Map<T, String>? _names;

  static const theme = Choice._('theme', {
    PaperTheme.white: 'white',
    PaperTheme.straw: 'straw',
    PaperTheme.night: 'night',
  });
  static const marker = Choice._('marker_color', {
    MarkerColor.yellow: 'yellow',
    MarkerColor.green: 'green',
    MarkerColor.pink: 'pink',
    MarkerColor.orange: 'orange',
    MarkerColor.blue: 'blue',
  });
  static const readingStep = Choice._('reading_scale', {0: '1', 1: '2', 2: '3', 3: '4', 4: '5'});
  static const translation = Choice._('translation_mode', {
    TranslationMode.shown: 'shown',
    TranslationMode.onTap: 'on_tap',
    TranslationMode.hidden: 'hidden',
  });
  static const pause = Choice._('sentence_pause', {
    PauseMode.none: 'none',
    PauseMode.oneSecond: 'one_second',
    PauseMode.twoSeconds: 'two_seconds',
    PauseMode.tap: 'tap',
  });
  static const speed = Choice._('speed', {
    ReadingSpeed.slow: 'slow',
    ReadingSpeed.calm: 'calm',
    ReadingSpeed.normal: 'normal',
  });

  /// The code of a voice of the catalog.
  static const voice = Choice<String>._('voice', null);
  static const reminder = Choice._('reminder_enabled', {true: 'true', false: 'false'});
  static const reminderTime = Choice<ClockTime>._('reminder_time', null);

  /// Null when nothing was chosen, or something that this version of the app does not know.
  T? _read(Map<String, String> stored) {
    final name = stored[_key];
    if (_names case final names?) {
      return names.entries.where((entry) => entry.value == name).firstOrNull?.key;
    }
    return name as T?;
  }

  String _write(T value) => _names?[value] ?? value as String;
}

/// How much help a story gives to a reader who has chosen nothing.
typedef _Help = ({ReadingSpeed speed, TranslationMode translation});

/// The levels of beginners, by their code in the catalog. This is the one place where the app names a level: the
/// catalog says which levels there are, but not what a reader needs at each.
const _helpForBeginners = <String, _Help>{
  'A1': (speed: ReadingSpeed.calm, translation: TranslationMode.shown),
  'A2': (speed: ReadingSpeed.calm, translation: TranslationMode.onTap),
};

/// Every level above them, and one that this version of the app does not know.
const _Help _helpAfterwards = (speed: ReadingSpeed.normal, translation: TranslationMode.hidden);

_Help _helpAt(String level) => _helpForBeginners[level] ?? _helpAfterwards;

/// What the reader has chosen, and what holds where they have chosen nothing.
@immutable
class Preferences {
  const Preferences([this._stored = const {}]);

  final Map<String, String> _stored;

  /// Null: like the phone.
  PaperTheme? get theme => Choice.theme._read(_stored);
  MarkerColor get marker => Choice.marker._read(_stored) ?? MarkerColor.yellow;
  int get readingStep => Choice.readingStep._read(_stored) ?? AppText.defaultReadingStep;
  PauseMode get pause => Choice.pause._read(_stored) ?? PauseMode.oneSecond;

  /// Null: the voice that the catalog names.
  String? get voice => Choice.voice._read(_stored);

  /// Whoever has not asked for it is not reminded.
  bool get wantsReminder => Choice.reminder._read(_stored) ?? false;

  /// In the evening, when most people have time to read.
  ClockTime get reminderTime => Choice.reminderTime._read(_stored) ?? const ClockTime.stored('20:00');

  /// Beginners hear the stories a little slower.
  ReadingSpeed speedFor(String level) => Choice.speed._read(_stored) ?? _helpAt(level).speed;

  /// The help fades as the level rises.
  TranslationMode translationFor(String level) => Choice.translation._read(_stored) ?? _helpAt(level).translation;

  @override
  bool operator ==(Object other) => other is Preferences && mapEquals(other._stored, _stored);

  @override
  int get hashCode => Object.hashAllUnordered(_stored.entries.map((entry) => Object.hash(entry.key, entry.value)));
}

class PreferencesStore {
  PreferencesStore(this._database);

  final AppDatabase _database;

  Stream<Preferences> watch() => _database
      .select(_database.settings)
      .watch()
      .map((rows) => Preferences({for (final row in rows) row.key: row.value}));

  /// Null takes the choice back.
  Future<void> choose<T extends Object>(Choice<T> choice, T? value) async {
    if (value == null) {
      await (_database.delete(_database.settings)..where((row) => row.key.equals(choice._key))).go();
    } else {
      final row = SettingsCompanion.insert(key: choice._key, value: choice._write(value));
      await _database.into(_database.settings).insertOnConflictUpdate(row);
    }
  }
}

final preferencesStoreProvider = Provider<PreferencesStore>((ref) => PreferencesStore(ref.watch(databaseProvider)));

/// What this phone knows of them. Screens read [preferencesProvider].
final savedPreferencesProvider = queryProvider<Preferences>((ref) => ref.watch(preferencesStoreProvider).watch());

final preferencesProvider = Provider<Preferences>(
  (ref) => ref.watch(savedPreferencesProvider).value ?? const Preferences(),
);
