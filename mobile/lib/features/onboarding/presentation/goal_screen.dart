import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/error_log.dart';
import 'package:litline/core/progress/daily_goal.dart';
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/features/onboarding/presentation/onboarding_page.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The third step: how much a day. When the answer is written down, the router leads on to the stories.
class GoalScreen extends ConsumerStatefulWidget {
  const GoalScreen({super.key, required this.level});

  final String level;

  @override
  ConsumerState<GoalScreen> createState() => _GoalScreenState();
}

class _GoalScreenState extends ConsumerState<GoalScreen> {
  int _minutes = DailyGoal.standard;
  bool _writing = false;

  Future<void> _finish() async {
    if (_writing) return;
    _writing = true;
    try {
      await ref.read(eventLogProvider).append(OnboardingCompleted(level: widget.level, dailyGoalMinutes: _minutes));
    } on Exception catch (error, stack) {
      logError(error, stack);
      _writing = false;
      if (mounted) showAppToast(context, AppLocalizations.of(context).save_failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return OnboardingPage(
      step: 3,
      button: AppButton(label: texts.onboarding_goal_action, onPressed: _finish),
      children: [
        OnboardingQuestion(title: texts.onboarding_goal_title, body: texts.onboarding_goal_body),
        for (final minutes in DailyGoal.choices)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s3),
            child: SelectBox(
              selected: minutes == _minutes,
              onPressed: () => setState(() => _minutes = minutes),
              child: Text(
                texts.onboarding_goal_choice(minutes),
                style: AppText.body.copyWith(color: AppColors.of(context).ink),
              ),
            ),
          ),
      ],
    );
  }
}
