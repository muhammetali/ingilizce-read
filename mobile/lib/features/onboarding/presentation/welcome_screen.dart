import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/features/onboarding/application/sample_sentence.dart';
import 'package:litline/features/onboarding/presentation/live_sentence.dart';
import 'package:litline/features/onboarding/presentation/onboarding_page.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The first step: what the app is, shown with a sentence that is being read.
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key, required this.onContinue});

  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    return OnboardingPage(
      step: 1,
      button: AppButton(label: texts.onboarding_welcome_action, onPressed: onContinue),
      children: [
        const SizedBox(height: Space.x8),
        const Align(alignment: AlignmentDirectional.centerStart, child: Wordmark()),
        const SizedBox(height: Space.x8),
        Semantics(
          header: true,
          child: Text(
            texts.onboarding_welcome_title,
            style: AppText.screenTitle.copyWith(color: AppColors.of(context).ink),
          ),
        ),
        const SizedBox(height: Space.x10),
        if (ref.watch(sampleSentenceProvider).value case final sentence?) LiveSentence(sentence: sentence),
      ],
    );
  }
}
