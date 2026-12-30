import 'package:design_system/design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/app/router.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class LitlineApp extends ConsumerWidget {
  const LitlineApp({super.key});

  /// The interface follows the text size of the phone up to here; every screen is tested with it.
  static const largestTextScale = 1.6;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.watch(preferencesProvider.select((preferences) => preferences.theme));
    final paper = chosen == null ? null : buildAppTheme(AppColors.forPaper(chosen));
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
        value: AppColors.of(context).brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: MediaQuery.withClampedTextScaling(maxScaleFactor: largestTextScale, child: child!),
      ),
    );
  }
}
