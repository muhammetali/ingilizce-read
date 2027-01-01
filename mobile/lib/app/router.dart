import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:litline/app/paths.dart';
import 'package:litline/app/tabs.dart';
import 'package:litline/app/update_screen.dart';
import 'package:litline/core/ads/ad_gate.dart';
import 'package:litline/core/config/update_required.dart';
import 'package:litline/core/progress/reader_profile.dart';
import 'package:litline/features/library/presentation/library_screen.dart';
import 'package:litline/features/onboarding/application/first_story.dart';
import 'package:litline/features/onboarding/presentation/goal_screen.dart';
import 'package:litline/features/onboarding/presentation/level_screen.dart';
import 'package:litline/features/onboarding/presentation/welcome_screen.dart';
import 'package:litline/features/preview/application/preview.dart';
import 'package:litline/features/preview/presentation/preview_sheet.dart';
import 'package:litline/features/preview/presentation/preview_strip.dart';
import 'package:litline/features/progress/presentation/progress_screen.dart';
import 'package:litline/features/quiz/presentation/quiz_screen.dart';
import 'package:litline/features/reader/presentation/reader_screen.dart';
import 'package:litline/features/review/presentation/review_screen.dart';
import 'package:litline/features/review/presentation/review_session_screen.dart';
import 'package:litline/features/settings/presentation/about_screen.dart';
import 'package:litline/features/settings/presentation/licenses_screen.dart';
import 'package:litline/features/settings/presentation/settings_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final changes = _Changes();
  final isPreview = ref.watch(leavePreviewProvider) != null;
  final router = GoRouter(
    initialLocation: Paths.library,
    refreshListenable: changes,
    redirect: (context, state) {
      if (ref.read(updateRequiredProvider)) return Paths.updateRequired;
      if (state.matchedLocation == Paths.updateRequired) return Paths.library;
      // Not known, because the database cannot be read: the library says so.
      final profile = ref.read(savedReaderProfileProvider).value;
      if (profile == null) return null;
      final isWelcome = state.matchedLocation.startsWith(Paths.onboarding);
      if (profile.isWelcomed) return isWelcome ? Paths.library : null;
      return isWelcome ? null : Paths.onboarding;
    },
    routes: [
      GoRoute(
        path: Paths.onboarding,
        builder: (context, state) => WelcomeScreen(onContinue: () => context.push(Paths.onboardingLevel)),
      ),
      GoRoute(
        path: Paths.onboardingLevel,
        builder: (context, state) => LevelScreen(onContinue: (level) => context.push(Paths.toGoal(level: level))),
      ),
      GoRoute(
        path: Paths.onboardingGoal,
        redirect: (context, state) => state.uri.queryParameters.containsKey(Paths.level) ? null : Paths.onboardingLevel,
        builder: (context, state) => GoalScreen(level: state.uri.queryParameters[Paths.level]!),
      ),
      GoRoute(
        path: Paths.reader,
        builder: (context, state) => ReaderScreen(
          storyId: state.pathParameters[Paths.storyId]!,
          fromStart: state.uri.queryParameters.containsKey(Paths.fromStart),
          onClose: () => _leave(context),
          // In its place, so that whoever leaves the quiz is back in the library.
          onQuiz: () {
            ref.read(adGateProvider).quizOpened();
            context.pushReplacement(Paths.toQuiz(state.pathParameters[Paths.storyId]!));
          },
        ),
      ),
      GoRoute(
        path: Paths.quiz,
        builder: (context, state) => _QuizPage(storyId: state.pathParameters[Paths.storyId]!),
      ),
      GoRoute(
        path: Paths.reviewSession,
        builder: (context, state) => ReviewSessionScreen(onClose: () => _leave(context)),
      ),
      GoRoute(
        path: Paths.settings,
        builder: (context, state) =>
            SettingsScreen(onBack: () => _leave(context), onAbout: () => context.push(Paths.about)),
      ),
      GoRoute(
        path: Paths.about,
        builder: (context, state) => AboutScreen(
          onBack: () => _leave(context),
          onLicenses: () => context.push(Paths.licenses),
          onPreview: isPreview ? null : () => showPreviewSheet(context),
        ),
      ),
      GoRoute(
        path: Paths.licenses,
        builder: (context, state) => LicensesScreen(
          onBack: () => _leave(context),
          onPackage: (package) => context.push(Paths.toLicense(package)),
        ),
      ),
      GoRoute(
        path: Paths.license,
        builder: (context, state) =>
            LicenseScreen(package: state.pathParameters[Paths.package]!, onBack: () => _leave(context)),
      ),
      GoRoute(path: Paths.updateRequired, builder: (context, state) => const UpdateScreen()),
      // Every tab keeps its own place while another one is open.
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => Tabs(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Paths.library,
                builder: (context, state) => PreviewStrip(
                  child: LibraryScreen(
                    onProgress: () => context.go(Paths.progress),
                    onStory: (id, {required fromStart}) {
                      // A story can be long on its way; by then the reader may be somewhere else.
                      if (GoRouter.of(context).state.matchedLocation != Paths.library) return;
                      context.push(Paths.toReader(id, fromStart: fromStart));
                    },
                  ),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Paths.review,
                builder: (context, state) => ReviewScreen(
                  onLibrary: () => context.go(Paths.library),
                  onStart: () => context.push(Paths.reviewSession),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Paths.progress,
                builder: (context, state) => ProgressScreen(onSettings: () => context.push(Paths.settings)),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref
    ..listen(savedReaderProfileProvider, (before, now) {
      final isOver = before?.value?.isWelcomed == false && (now.value?.isWelcomed ?? false);
      final first = isOver ? ref.read(firstStoryProvider.notifier).take() : null;
      if (first == null) return changes.happened();
      // The welcome is over and has a story ready: it opens, and the library lies below it.
      router.go(Paths.library);
      unawaited(router.push(Paths.toReader(first)));
    })
    ..listen(updateRequiredProvider, (_, _) => changes.happened())
    ..onDispose(router.dispose)
    ..onDispose(changes.dispose);
  return router;
});

/// The questions about a story. The reader leaves them through the gate of the ads, once.
class _QuizPage extends ConsumerStatefulWidget {
  const _QuizPage({required this.storyId});

  final String storyId;

  @override
  ConsumerState<_QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends ConsumerState<_QuizPage> {
  bool _isLeaving = false;

  /// Something may cover the screen first. A second tap while it comes up says nothing new: nothing opens behind it.
  Future<void> _goOn(String? next) async {
    if (_isLeaving) return;
    _isLeaving = true;
    try {
      await ref.read(adGateProvider).quizLeft();
    } on Object {
      _isLeaving = false;
      rethrow;
    }
    if (!mounted) return;
    next == null ? _leave(context) : context.pushReplacement(Paths.toReader(next));
  }

  @override
  Widget build(BuildContext context) =>
      QuizScreen(storyId: widget.storyId, onClose: () => _leave(context), onGoOn: _goOn);
}

/// Leaves a page that fills the screen.
void _leave(BuildContext context) => context.canPop() ? context.pop() : context.go(Paths.library);

/// Tells the router to look again where the reader belongs.
class _Changes extends ChangeNotifier {
  void happened() => notifyListeners();
}
