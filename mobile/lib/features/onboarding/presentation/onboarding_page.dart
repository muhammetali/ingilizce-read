import 'package:design_system/design_system.dart';
import 'package:go_router/go_router.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The frame of a step of the welcome: how far it is, what it asks, and one button that is always in sight.
class OnboardingPage extends StatelessWidget {
  const OnboardingPage({super.key, required this.step, required this.children, required this.button});

  static const steps = 3;

  final int step;
  final List<Widget> children;
  final Widget button;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final canGoBack = GoRouter.of(context).canPop();
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: _Column(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: Space.s9,
                child: Row(
                  children: [
                    if (canGoBack)
                      IconButton(
                        onPressed: context.pop,
                        tooltip: texts.onboarding_back,
                        color: AppColors.of(context).ink,
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                    SizedBox(width: canGoBack ? Space.s2 : Space.screen),
                    Expanded(
                      child: StepLine(step: step, steps: steps, semanticLabel: texts.onboarding_step(step)),
                    ),
                    const SizedBox(width: Space.screen),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: Space.screen, vertical: Space.s6),
                  children: children,
                ),
              ),
            ],
          ),
        ),
      ),
      // Not in the body: a message at the bottom of the screen would lie on it.
      bottomNavigationBar: SafeArea(
        top: false,
        child: _Column(
          heightFactor: 1,
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.screen, Space.s3, Space.screen, Space.s4),
            child: SizedBox(width: double.infinity, child: button),
          ),
        ),
      ),
    );
  }
}

/// Keeps the lines short on a wide screen.
class _Column extends StatelessWidget {
  const _Column(this.child, {this.heightFactor});

  final Widget child;
  final double? heightFactor;

  @override
  Widget build(BuildContext context) => Align(
    heightFactor: heightFactor,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: Space.readingColumn),
      child: child,
    ),
  );
}

/// The question of a step with what helps to answer it.
class OnboardingQuestion extends StatelessWidget {
  const OnboardingQuestion({super.key, required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: AppText.screenTitle.copyWith(color: colors.ink)),
          ),
          const SizedBox(height: Space.s2),
          Text(body, style: AppText.body.copyWith(color: colors.pencil)),
        ],
      ),
    );
  }
}
