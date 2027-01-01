import 'package:drift/drift.dart';
import 'package:litline/core/database/converters.dart';
import 'package:litline/core/progress/local_day.dart';

// The catalog as this phone last saw it. It can be thrown away and fetched again.

@DataClassName('CatalogStateRow')
class CatalogState extends Table {
  TextColumn get course => text()();
  IntColumn get version => integer()();

  /// Its BCP 47 code.
  TextColumn get learningLanguage => text()();
  TextColumn get manifestSha256 => text()();
  IntColumn get fetchedAt => integer().map(const MomentConverter())();

  @override
  Set<Column<Object>> get primaryKey => {course};
}

/// The file that the catalog of a course was read from, as it came. A later version of the app reads it again and
/// finds in it what this one left out. Not a column of [CatalogState]: that is read with every list, and the file is
/// large.
@DataClassName('CatalogFileRow')
class CatalogFiles extends Table {
  TextColumn get course => text()();
  BlobColumn get body => blob()();

  @override
  Set<Column<Object>> get primaryKey => {course};
}

@DataClassName('LevelRow')
class Levels extends Table {
  TextColumn get course => text()();
  TextColumn get code => text()();
  IntColumn get sortOrder => integer()();
  TextColumn get title => text()();
  TextColumn get description => text()();
  TextColumn get sample => text()();

  @override
  Set<Column<Object>> get primaryKey => {course, code};
}

/// The voices that read the stories of a course, in the order they are offered.
@DataClassName('VoiceRow')
class Voices extends Table {
  TextColumn get course => text()();
  TextColumn get code => text()();
  IntColumn get sortOrder => integer()();
  TextColumn get name => text()();
  TextColumn get gender => text()();
  TextColumn get accent => text()();
  BoolColumn get isDefault => boolean()();

  @override
  Set<Column<Object>> get primaryKey => {course, code};
}

@DataClassName('UnitRow')
class Units extends Table {
  TextColumn get id => text()();
  TextColumn get course => text()();
  TextColumn get levelCode => text()();
  IntColumn get sortOrder => integer()();
  TextColumn get title => text()();
  TextColumn get titleSupport => text()();
  TextColumn get summary => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('StoryRow')
class Stories extends Table {
  TextColumn get id => text()();
  TextColumn get unitId => text().references(Units, #id, onDelete: KeyAction.cascade)();
  TextColumn get course => text()();
  TextColumn get levelCode => text()();
  IntColumn get sortOrder => integer()();
  TextColumn get title => text()();
  TextColumn get titleSupport => text()();
  IntColumn get wordCount => integer()();
  IntColumn get sentenceCount => integer()();
  IntColumn get durationMs => integer()();
  TextColumn get newLexemes => text().map(textsConverter)();
  TextColumn get files => text().map(storyFilesConverter)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

enum DownloadKind implements Coded {
  base('base'),
  support('support'),
  audio('audio'),
  timings('timings'),
  wordsAudio('words_audio'),
  words('words');

  const DownloadKind(this.code);
  @override
  final String code;
}

/// The files of the stories that are on this phone. A row is written when its file is there and has been checked.
@DataClassName('DownloadRow')
class Downloads extends Table {
  TextColumn get storyId => text()();
  TextColumn get kind => text().map(const CodeConverter(DownloadKind.values))();

  /// Empty for the files that belong to no voice; never null, because nulls are not equal in a key.
  TextColumn get voice => text().withDefault(const Constant(''))();
  TextColumn get sha256 => text()();

  /// Its name in the folder of the app. Not its path: iOS moves the folder with every update of the app.
  TextColumn get name => text()();
  IntColumn get bytes => integer()();

  @override
  Set<Column<Object>> get primaryKey => {storyId, kind, voice};
}

// The event log: the only source of the reader's progress. Rows are added and never changed; see append_only.drift.

enum EventType implements Coded {
  onboardingCompleted('onboarding_completed'),
  levelChanged('level_changed'),
  levelKept('level_kept'),
  dailyGoalChanged('daily_goal_changed'),
  storyOpened('story_opened'),
  sentenceFinished('sentence_finished'),
  wordTapped('word_tapped'),
  translationRevealed('translation_revealed'),
  storyCompleted('story_completed'),
  quizAnswered('quiz_answered'),
  quizCompleted('quiz_completed'),
  reviewAnswered('review_answered'),
  activeTime('active_time');

  const EventType(this.code);
  @override
  final String code;
}

@DataClassName('EventRow')
@TableIndex(name: 'events_by_type', columns: {#type})
class Events extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get uuid => text().unique()();
  TextColumn get type => text().map(const CodeConverter(EventType.values))();
  TextColumn get course => text()();
  TextColumn get storyId => text().nullable()();
  TextColumn get payload => text().map(payloadConverter)();
  IntColumn get occurredAt => integer().map(const MomentConverter())();

  /// YYYY-MM-DD. A day ends at four in the morning.
  TextColumn get localDay => text().map(const LocalDayConverter())();
  IntColumn get appBuild => integer()();
}

// Worked out from the events; can be built again from them at any time.

enum StoryState implements Coded {
  notStarted('not_started'),
  inProgress('in_progress'),
  completed('completed');

  const StoryState(this.code);
  @override
  final String code;
}

@DataClassName('StoryProgressRow')
class StoryProgress extends Table {
  TextColumn get storyId => text()();
  TextColumn get state => text().map(const CodeConverter(StoryState.values))();

  /// When it was opened last: the story to go on with is the latest of these.
  IntColumn get openedAt => integer().map(const MomentConverter()).nullable()();

  /// Where to go on; null when no sentence is finished yet, and when all of them are.
  IntColumn get lastSentence => integer().nullable()();
  IntColumn get completedCount => integer().withDefault(const Constant(0))();
  RealColumn get bestQuizRatio => real().nullable()();
  IntColumn get completedAt => integer().map(const MomentConverter()).nullable()();

  @override
  Set<Column<Object>> get primaryKey => {storyId};
}

@DataClassName('LexemeStateRow')
class LexemeState extends Table {
  TextColumn get course => text()();
  TextColumn get lexeme => text()();

  /// The boxes of `BoxScheduler`, and the one after the last: learned. The numbers stand here because a saved schema
  /// cannot follow a list; database_test.dart holds them to it.
  // ignore: recursive_getters, this is how Drift names the column inside its own check
  IntColumn get box => integer().check(box.isBetweenValues(1, 6))();

  /// Null when it is learned: then it is not asked any more.
  TextColumn get dueDay => text().map(const LocalDayConverter()).nullable()();
  TextColumn get lastAskedDay => text().map(const LocalDayConverter()).nullable()();
  IntColumn get tapCount => integer().withDefault(const Constant(0))();
  IntColumn get wrongCount => integer().withDefault(const Constant(0))();

  // The sentence the word was met in, kept here so that its card outlives the files of the story.
  TextColumn get storyId => text()();
  IntColumn get sentenceIndex => integer()();
  IntColumn get tokenIndex => integer()();
  TextColumn get sentenceText => text()();
  IntColumn get tokenStart => integer()();
  IntColumn get tokenEnd => integer()();
  TextColumn get contextGloss => text()();
  TextColumn get lexemeGloss => text()();
  IntColumn get firstSeenAt => integer().map(const MomentConverter())();

  @override
  Set<Column<Object>> get primaryKey => {course, lexeme};
}

@DataClassName('DailyActivityRow')
class DailyActivity extends Table {
  TextColumn get localDay => text().map(const LocalDayConverter())();
  IntColumn get activeSeconds => integer().withDefault(const Constant(0))();
  IntColumn get storiesCompleted => integer().withDefault(const Constant(0))();
  IntColumn get reviewsDone => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {localDay};
}

/// What the server said last about the settings that can change without a new version of the app. One row.
@DataClassName('RemoteConfigRow')
class RemoteConfigState extends Table {
  // ignore: recursive_getters, this is how Drift names the column inside its own check
  IntColumn get id => integer().check(id.equals(1))();

  /// As it came. It is read when it is needed: another version of the app may expect something else of it.
  TextColumn get body => text()();
  IntColumn get fetchedAt => integer().map(const MomentConverter())();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// The last advertisement that filled the screen. One row, and none before the first.
@DataClassName('LastInterstitialRow')
class LastInterstitial extends Table {
  // ignore: recursive_getters, this is how Drift names the column inside its own check
  IntColumn get id => integer().check(id.equals(1))();
  IntColumn get shownAt => integer().map(const MomentConverter())();

  /// How often a story had been finished by then.
  IntColumn get storiesFinished => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

// What the reader prefers. Level and daily goal are not here: they follow from the events.

@DataClassName('SettingRow')
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}
