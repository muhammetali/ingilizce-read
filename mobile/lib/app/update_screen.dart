import 'package:design_system/design_system.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// All that a version shows which the server does not serve any more. There is no way past it.
class UpdateScreen extends StatelessWidget {
  const UpdateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: ReadingColumn(
          child: StateMessage(title: texts.update_title, body: texts.update_body),
        ),
      ),
    );
  }
}
