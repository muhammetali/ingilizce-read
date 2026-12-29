import 'package:design_system/design_system.dart';
import 'package:flutter/widgets.dart';
import 'package:litline/l10n/generated/app_localizations.dart';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      TitledPage(title: AppLocalizations.of(context).progress_title, children: const []);
}
