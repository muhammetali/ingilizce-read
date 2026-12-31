import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/ads/ad_gate.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/content/stored_stories.dart';
import 'package:litline/core/device/web_pages.dart';
import 'package:litline/core/progress/reader_profile.dart';
import 'package:litline/core/reminders/reminders.dart';
import 'package:litline/core/widgets/goal_sheet.dart';
import 'package:litline/core/widgets/level_sheet.dart';
import 'package:litline/core/widgets/reading_settings.dart';
import 'package:litline/features/settings/presentation/downloads_sheet.dart';
import 'package:litline/features/settings/presentation/reminder_sheet.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Everything that can be set, one line for each, with how it is set now.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key, required this.onBack, required this.onAbout});

  final VoidCallback onBack;
  final VoidCallback onAbout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    final ReaderProfile(:level, :dailyGoalMinutes) = ref.watch(readerProfileProvider);
    final (:time, :isOn, isBlocked: _) = ref.watch(reminderProvider);
    final stories = ref.watch(storiesOnPhoneProvider).value;
    return Scaffold(
      body: TitledPage(
        title: texts.settings_title,
        back: BackArrow(label: texts.back, onPressed: onBack),
        children: [
          const SizedBox(height: Space.s4),
          for (final row in [
            SettingTile(
              title: texts.settings_level,
              value: level,
              onPressed: () => unawaited(showLevelSheet(context, ref)),
            ),
            SettingTile(
              title: texts.daily_goal,
              value: texts.minutes(dailyGoalMinutes),
              onPressed: () => unawaited(showGoalSheet(context, ref)),
            ),
            SettingTile(
              title: texts.reminder_title,
              value: isOn ? clockText(context, time) : texts.reminder_off,
              onPressed: () => unawaited(showReminder(context)),
            ),
            // How a story looks and sounds at first depends on the level.
            if (level != null)
              SettingTile(
                title: texts.reading_settings,
                onPressed: () => unawaited(showReadingSettings(context, level: level)),
              ),
            SettingTile(
              title: texts.downloads_title,
              value: stories == null ? null : downloadsSize(texts, stories.values),
              onPressed: () => unawaited(showDownloads(context, ref)),
            ),
            if (ref.watch(adGateProvider).changeChoices case final changeChoices?)
              SettingTile(title: texts.ad_choices, onPressed: () => unawaited(changeChoices())),
            SettingTile(title: texts.privacy_policy, onPressed: () => unawaited(_openPrivacyPolicy(context, ref))),
            SettingTile(title: texts.about_title, onPressed: onAbout),
          ]) ...[row, const Divider(indent: Space.screen, endIndent: Space.screen)],
        ],
      ),
    );
  }

  Future<void> _openPrivacyPolicy(BuildContext context, WidgetRef ref) async {
    final texts = AppLocalizations.of(context);
    final page = ref.read(envProvider).siteBase.resolve(texts.privacy_policy_page);
    final isOpen = await ref.read(openWebPageProvider)(page);
    if (!isOpen && context.mounted) showAppToast(context, texts.page_failed('${page.authority}${page.path}'));
  }
}
