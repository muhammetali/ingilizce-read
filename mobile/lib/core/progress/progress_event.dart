import 'package:litline/core/database/converters.dart';
import 'package:litline/core/database/tables.dart';

/// How a story is gone through: listening with help, or once more without the translations.
enum ReadingMode implements Coded {
  listen('listen'),
  reread('reread');

  const ReadingMode(this.code);
  @override
  final String code;
}

enum LevelChangeReason implements Coded {
  manual('manual'),
  suggested('suggested');

  const LevelChangeReason(this.code);
  @override
  final String code;
}

enum QuizItemKind implements Coded {
  question('question'),
  word('word'),
  listening('listening');

  const QuizItemKind(this.code);
  @override
  final String code;
}

/// The screens whose time counts for the daily goal.
enum ActiveScreen implements Coded {
  reader('reader'),
  quiz('quiz'),
  review('review');

  const ActiveScreen(this.code);
  @override
  final String code;
}

/// A word as it stands in its sentence, without the capital that only the beginning of a sentence gives it.
String wordIn(String sentence, {required int start, required int end, required String lexeme}) {
  final word = sentence.substring(start, end);
  final isSmall = lexeme[0] == lexeme[0].toLowerCase();
  return isSmall ? word[0].toLowerCase() + word.substring(1) : word;
}

/// A word with the sentence it was met in: enough to show its card when the story is no longer on the phone.
class MetWord {
  const MetWord({
    required this.lexeme,
    required this.sentence,
    required this.token,
    required this.sentenceText,
    required this.tokenStart,
    required this.tokenEnd,
    required this.contextGloss,
    required this.lexemeGloss,
  });

  factory MetWord._read(_Payload payload) {
    final context = payload['context']! as _Payload;
    return MetWord(
      lexeme: payload['lexeme']! as String,
      sentence: payload['sentence']! as int,
      token: payload['token']! as int,
      sentenceText: context['sentence_text']! as String,
      tokenStart: context['token_start']! as int,
      tokenEnd: context['token_end']! as int,
      contextGloss: context['context_gloss']! as String,
      lexemeGloss: context['lexeme_gloss']! as String,
    );
  }

  final String lexeme;
  final int sentence;
  final int token;
  final String sentenceText;

  /// Offsets into [sentenceText] as Dart counts them, end exclusive.
  final int tokenStart;
  final int tokenEnd;

  String get word => wordIn(sentenceText, start: tokenStart, end: tokenEnd, lexeme: lexeme);

  /// What it means in this sentence.
  final String contextGloss;

  /// What it means in general.
  final String lexemeGloss;

  _Payload get _payload => {
    'lexeme': lexeme,
    'sentence': sentence,
    'token': token,
    'context': {
      'sentence_text': sentenceText,
      'token_start': tokenStart,
      'token_end': tokenEnd,
      'context_gloss': contextGloss,
      'lexeme_gloss': lexemeGloss,
    },
  };
}

typedef _Payload = Map<String, Object?>;

/// Something the reader did. These are the only source of the progress, and their names and payloads are read by every
/// later version of the app: a new fact gets a new key, a key never changes its meaning.
sealed class ProgressEvent {
  const ProgressEvent({this.storyId});

  factory ProgressEvent.read(EventType type, {String? storyId, required Map<String, Object?> payload}) =>
      switch (type) {
        EventType.onboardingCompleted => OnboardingCompleted(
          level: payload['level']! as String,
          dailyGoalMinutes: payload['daily_goal_minutes']! as int,
        ),
        EventType.levelChanged => LevelChanged(
          from: payload['from']! as String,
          to: payload['to']! as String,
          reason: _coded(LevelChangeReason.values, payload['reason']),
        ),
        EventType.levelKept => LevelKept(level: payload['level']! as String, offered: payload['offered']! as String),
        EventType.dailyGoalChanged => DailyGoalChanged(minutes: payload['minutes']! as int),
        EventType.storyOpened => StoryOpened(storyId!),
        EventType.sentenceFinished => SentenceFinished(
          storyId!,
          sentence: payload['sentence']! as int,
          mode: _coded(ReadingMode.values, payload['mode']),
        ),
        EventType.wordTapped => WordTapped(
          storyId!,
          sentence: payload['sentence']! as int,
          token: payload['token']! as int,
          word: payload['lexeme'] == null ? null : MetWord._read(payload),
        ),
        EventType.translationRevealed => TranslationRevealed(storyId!, sentence: payload['sentence']! as int),
        EventType.storyCompleted => StoryCompleted(
          storyId!,
          mode: _coded(ReadingMode.values, payload['mode']),
          seconds: payload['seconds']! as int,
        ),
        EventType.quizAnswered => QuizAnswered(
          storyId!,
          kind: _coded(QuizItemKind.values, payload['item_kind']),
          index: payload['item_index']! as int,
          correct: payload['correct']! as bool,
          word: payload['lexeme'] == null ? null : MetWord._read(payload),
        ),
        EventType.quizCompleted => QuizCompleted(
          storyId!,
          correct: payload['correct']! as int,
          total: payload['total']! as int,
        ),
        EventType.reviewAnswered => ReviewAnswered(
          lexeme: payload['lexeme']! as String,
          correct: payload['correct']! as bool,
        ),
        EventType.activeTime => ActiveTime(
          storyId: storyId,
          seconds: payload['seconds']! as int,
          screen: _coded(ActiveScreen.values, payload['screen']),
        ),
      };

  static T _coded<T extends Coded>(List<T> values, Object? code) => values.firstWhere((value) => value.code == code);

  final String? storyId;
  EventType get type;
  Map<String, Object?> get payload;
}

class OnboardingCompleted extends ProgressEvent {
  const OnboardingCompleted({required this.level, required this.dailyGoalMinutes});

  final String level;
  final int dailyGoalMinutes;

  @override
  EventType get type => EventType.onboardingCompleted;
  @override
  Map<String, Object?> get payload => {'level': level, 'daily_goal_minutes': dailyGoalMinutes};
}

class LevelChanged extends ProgressEvent {
  const LevelChanged({required this.from, required this.to, required this.reason});

  final String from;
  final String to;
  final LevelChangeReason reason;

  @override
  EventType get type => EventType.levelChanged;
  @override
  Map<String, Object?> get payload => {'from': from, 'to': to, 'reason': reason.code};
}

/// Another level was recommended, and the reader did not want it.
class LevelKept extends ProgressEvent {
  const LevelKept({required this.level, required this.offered});

  final String level;
  final String offered;

  @override
  EventType get type => EventType.levelKept;
  @override
  Map<String, Object?> get payload => {'level': level, 'offered': offered};
}

class DailyGoalChanged extends ProgressEvent {
  const DailyGoalChanged({required this.minutes});

  final int minutes;

  @override
  EventType get type => EventType.dailyGoalChanged;
  @override
  Map<String, Object?> get payload => {'minutes': minutes};
}

class StoryOpened extends ProgressEvent {
  const StoryOpened(String storyId) : super(storyId: storyId);

  @override
  EventType get type => EventType.storyOpened;
  @override
  Map<String, Object?> get payload => const {};
}

class SentenceFinished extends ProgressEvent {
  const SentenceFinished(String storyId, {required this.sentence, required this.mode}) : super(storyId: storyId);

  final int sentence;
  final ReadingMode mode;

  @override
  EventType get type => EventType.sentenceFinished;
  @override
  Map<String, Object?> get payload => {'sentence': sentence, 'mode': mode.code};
}

class WordTapped extends ProgressEvent {
  const WordTapped(String storyId, {required this.sentence, required this.token, required this.word})
    : super(storyId: storyId);

  final int sentence;
  final int token;

  /// Null for a name of a person or a place, which nobody has to learn.
  final MetWord? word;

  @override
  EventType get type => EventType.wordTapped;
  @override
  Map<String, Object?> get payload => {'sentence': sentence, 'token': token, 'lexeme': null, ...?word?._payload};
}

class TranslationRevealed extends ProgressEvent {
  const TranslationRevealed(String storyId, {required this.sentence}) : super(storyId: storyId);

  final int sentence;

  @override
  EventType get type => EventType.translationRevealed;
  @override
  Map<String, Object?> get payload => {'sentence': sentence};
}

class StoryCompleted extends ProgressEvent {
  const StoryCompleted(String storyId, {required this.mode, required this.seconds}) : super(storyId: storyId);

  final ReadingMode mode;
  final int seconds;

  /// What "a story is finished" means, for everyone who counts stories: it was listened to its end. Going through it
  /// once more without its translations belongs to the same story; listening to it again another time is one more.
  bool get finishesStory => mode == ReadingMode.listen;

  @override
  EventType get type => EventType.storyCompleted;
  @override
  Map<String, Object?> get payload => {'mode': mode.code, 'seconds': seconds};
}

class QuizAnswered extends ProgressEvent {
  const QuizAnswered(String storyId, {required this.kind, required this.index, required this.correct, this.word})
    : super(storyId: storyId);

  final QuizItemKind kind;

  /// The place of the question among those of its kind in the published story.
  final int index;
  final bool correct;

  /// Only of a question about a word.
  final MetWord? word;

  @override
  EventType get type => EventType.quizAnswered;
  @override
  Map<String, Object?> get payload => {
    'item_kind': kind.code,
    'item_index': index,
    'correct': correct,
    ...?word?._payload,
  };
}

class QuizCompleted extends ProgressEvent {
  const QuizCompleted(String storyId, {required this.correct, required this.total}) : super(storyId: storyId);

  final int correct;
  final int total;

  @override
  EventType get type => EventType.quizCompleted;
  @override
  Map<String, Object?> get payload => {'correct': correct, 'total': total};
}

class ReviewAnswered extends ProgressEvent {
  const ReviewAnswered({required this.lexeme, required this.correct});

  final String lexeme;
  final bool correct;

  @override
  EventType get type => EventType.reviewAnswered;
  @override
  Map<String, Object?> get payload => {'lexeme': lexeme, 'correct': correct};
}

class ActiveTime extends ProgressEvent {
  /// With the story that it was spent on, if there is one.
  const ActiveTime({required this.seconds, required this.screen, super.storyId});

  final int seconds;
  final ActiveScreen screen;

  @override
  EventType get type => EventType.activeTime;
  @override
  Map<String, Object?> get payload => {'seconds': seconds, 'screen': screen.code};
}
