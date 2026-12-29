import 'package:design_system/design_system.dart';
import 'package:flutter/widgets.dart';
import 'package:litline/l10n/generated/app_localizations.dart';

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      TitledPage(title: AppLocalizations.of(context).library_title, children: const []);
}
