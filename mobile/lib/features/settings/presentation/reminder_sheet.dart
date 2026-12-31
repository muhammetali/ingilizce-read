import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/error_log.dart';
import 'package:litline/core/reminders/clock_time.dart';
import 'package:litline/core/reminders/reminders.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/core/widgets/choices.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Lets the reader turn the daily reminder on and off, and choose its time.
Future<void> showReminder(BuildContext context) => showAppSheet<void>(context, builder: (_) => const _ReminderSheet());

/// As the phone writes its times.
String clockText(BuildContext context, ClockTime time) =>
    TimeOfDay(hour: time.hour, minute: time.minute).format(context);

class _ReminderSheet extends ConsumerStatefulWidget {
  const _ReminderSheet();

  @override
  ConsumerState<_ReminderSheet> createState() => _ReminderSheetState();
}

class _ReminderSheetState extends ConsumerState<_ReminderSheet> with KeepsChoices {
  /// The full hours are enough, and all of them can be seen at once.
  static final _hours = [for (var hour = 0; hour < 24; hour++) ClockTime(hour: hour, minute: 0)];

  Future<void> _turn({required bool on}) async {
    // Only now is there a reason for the phone to ask. Its answer is read from the phone, not kept here.
    if (on) await attempt(ref.read(reminderPermissionProvider.notifier).ask());
    if (mounted) await choose(Choice.reminder, on);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final (:time, :isOn, :isBlocked) = ref.watch(reminderProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(texts.reminder_title, style: AppText.sectionTitle.copyWith(color: colors.ink)),
        ),
        const SizedBox(height: Space.x2),
        Text(texts.reminder_about, style: AppText.body.copyWith(color: colors.pencil)),
        const SizedBox(height: Space.x4),
        SegmentedChoice(
          options: [(false, texts.reminder_off), (true, texts.reminder_on)],
          value: isOn,
          onChanged: (on) => _turn(on: on),
        ),
        if (isLost || isBlocked)
          Padding(
            padding: const EdgeInsets.only(top: Space.x2),
            child: ChoiceWarning(isLost ? texts.save_failed : texts.reminder_blocked),
          ),
        if (isOn)
          NamedChoice(
            name: texts.reminder_time,
            child: SegmentedChoice(
              options: [for (final hour in _hours) (hour, clockText(context, hour))],
              value: time,
              onChanged: (hour) => choose(Choice.reminderTime, hour),
            ),
          ),
      ],
    );
  }
}
