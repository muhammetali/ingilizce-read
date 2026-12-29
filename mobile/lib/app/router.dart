import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:litline/app/paths.dart';
import 'package:litline/app/tabs.dart';
import 'package:litline/features/library/presentation/library_screen.dart';
import 'package:litline/features/progress/presentation/progress_screen.dart';
import 'package:litline/features/review/presentation/review_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: Paths.library,
    routes: [
      // Every tab keeps its own place while another one is open.
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => Tabs(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: Paths.library, builder: (context, state) => const LibraryScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: Paths.review, builder: (context, state) => const ReviewScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: Paths.progress, builder: (context, state) => const ProgressScreen())],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
