import 'package:design_system/design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/app/launch_paper.dart';
import 'package:litline/app/paths.dart';
import 'package:litline/app/router.dart';
import 'package:litline/core/content/learned_language.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/features/preview/application/preview.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The app, or the preview in its place while that is open.
class AppRoot extends ConsumerWidget {
  const AppRoot({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(previewProvider, (_, preview) {
      // Whoever comes back from the preview is in the library, too.
      if (preview != null) ref.read(routerProvider).go(Paths.library);
    });
    // The choices of the reader, not those of a preview.
    ref.watch(launchPaperProvider);
    final preview = ref.watch(previewProvider);
    return preview == null ? const LitlineApp() : _PreviewApp(preview, key: ObjectKey(preview));
  }
}

class _PreviewApp extends StatefulWidget {
  const _PreviewApp(this.container, {super.key});

  final ProviderContainer container;

  @override
  State<_PreviewApp> createState() => _PreviewAppState();
}

class _PreviewAppState extends State<_PreviewApp> {
  @override
  void dispose() {
    // Nothing on the screen uses it any more: what is inside goes first.
    widget.container.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      UncontrolledProviderScope(container: widget.container, child: const LitlineApp());
}

class LitlineApp extends ConsumerWidget {
  const LitlineApp({super.key});

  /// The interface follows the text size of the phone up to here; every screen is tested with it.
  static const largestTextScale = 1.6;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.watch(preferencesProvider.select((preferences) => preferences.theme));
    final paper = chosen == null ? null : buildAppTheme(AppColors.forPaper(chosen));
    final learned = ref.watch(learnedLanguageProvider.select((language) => language.value));
    return MaterialApp.router(
      title: Wordmark.name,
      debugShowCheckedModeBanner: false,
      routerConfig: ref.watch(routerProvider),
      // Without a choice it is like the phone.
      theme: paper ?? buildAppTheme(AppColors.white),
      darkTheme: paper ?? buildAppTheme(AppColors.night),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: systemBarsOn(AppColors.of(context)),
        child: LearnedLanguage(
          locale: learned,
          child: MediaQuery.withClampedTextScaling(maxScaleFactor: largestTextScale, child: child!),
        ),
      ),
    );
  }
}

/// The bars of the phone, above and below the app, on a paper: they have its colour, and what they show is dark on a
/// light paper and light on a dark one.
///
/// Android up to 14 paints the bars in these colours. From 15 on it ignores them: the app reaches from edge to edge and
/// the paper itself is seen behind the bars. The iPhone has only the bar at the top and is told how bright it is.
SystemUiOverlayStyle systemBarsOn(AppColors colors) {
  final signs = colors.brightness == Brightness.dark ? Brightness.light : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: colors.paper,
    statusBarIconBrightness: signs,
    statusBarBrightness: colors.brightness,
    systemNavigationBarColor: colors.paper,
    systemNavigationBarIconBrightness: signs,
  );
}
