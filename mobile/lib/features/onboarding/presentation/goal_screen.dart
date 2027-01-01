import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/progress/daily_goal.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/widgets/goal_sheet.dart';
import 'package:litline/core/widgets/write_down.dart';
import 'package:litline/features/onboarding/application/first_story.dart';
import 'package:litline/features/onboarding/presentation/onboarding_page.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The third step: how much a day. The last button gets the first story ready and writes the answers down; the router
/// leads on from there.
class GoalScreen extends ConsumerStatefulWidget {
  const GoalScreen({super.key, required this.level});

  final String level;

  @override
  ConsumerState<GoalScreen> createState() => _GoalScreenState();
}

class _GoalScreenState extends ConsumerState<GoalScreen> {
  int _minutes = DailyGoal.standard;

  /// From the tap on the button until the answers cannot be written down, or this page is gone.
  bool _isBusy = false;

  Future<void> _finish() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    await ref.read(firstStoryProvider.notifier).prepare(widget.level);
    if (!mounted) return;
    final event = OnboardingCompleted(level: widget.level, dailyGoalMinutes: _minutes);
    final isWritten = await writeDown(context, ref, event);
    if (!isWritten && mounted) setState(() => _isBusy = false);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return OnboardingPage(
      step: 3,
      button: AppButton(
        label: texts.onboarding_goal_action,
        busyLabel: _isBusy ? texts.onboarding_goal_busy : null,
        onPressed: _finish,
      ),
      children: [
        OnboardingQuestion(title: texts.onboarding_goal_title, body: texts.onboarding_goal_body),
        GoalChoice(value: _minutes, onChanged: (minutes) => setState(() => _minutes = minutes)),
      ],
    );
  }
}
