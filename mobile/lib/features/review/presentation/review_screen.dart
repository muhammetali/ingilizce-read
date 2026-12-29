import 'package:design_system/design_system.dart';
import 'package:flutter/widgets.dart';
import 'package:litline/l10n/generated/app_localizations.dart';

class ReviewScreen extends StatelessWidget {
  const ReviewScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      TitledPage(title: AppLocalizations.of(context).review_title, children: const []);
}
