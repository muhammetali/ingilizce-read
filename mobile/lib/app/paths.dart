/// The addresses of the screens.
abstract final class Paths {
  static const onboarding = '/onboarding';
  static const onboardingLevel = '$onboarding/level';
  static const onboardingGoal = '$onboarding/goal';
  static const library = '/library';
  static const review = '/review';
  static const reviewSession = '$review/session';
  static const progress = '/progress';
  static const settings = '/settings';
  static const about = '$settings/about';
  static const licenses = '$about/licenses';
  static const license = '$licenses/:$package';
  static const updateRequired = '/update-required';

  static const _reader = '/reader';
  static const reader = '$_reader/:$storyId';

  static const _quiz = '/quiz';
  static const quiz = '$_quiz/:$storyId';

  static const storyId = 'storyId';
  static const level = 'level';
  static const package = 'package';

  /// Whether a story begins anew, wherever it was left.
  static const fromStart = 'from-start';

  static String toGoal({required String level}) => _with(onboardingGoal, {Paths.level: level});
  static String toReader(String storyId, {bool fromStart = false}) =>
      _with('$_reader/${Uri.encodeComponent(storyId)}', {if (fromStart) Paths.fromStart: ''});

  static String toLicense(String package) => '$licenses/${Uri.encodeComponent(package)}';

  static String toQuiz(String storyId) => '$_quiz/${Uri.encodeComponent(storyId)}';

  static String _with(String path, Map<String, String> parameters) =>
      parameters.isEmpty ? path : '$path?${Uri(queryParameters: parameters).query}';
}
