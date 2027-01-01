import 'package:design_system/design_system.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/features/settings/application/licenses.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Whose software is in the app.
class LicensesScreen extends StatelessWidget {
  const LicensesScreen({super.key, required this.onBack, required this.onPackage});

  final VoidCallback onBack;
  final ValueChanged<String> onPackage;

  @override
  Widget build(BuildContext context) => _LicensePage(
    title: AppLocalizations.of(context).about_licenses,
    onBack: onBack,
    children: (licenses) => [
      for (final package in licenses.keys) ...[
        SettingTile(title: _breakable(package), onPressed: () => onPackage(package)),
        Divider(indent: context.gutter, endIndent: context.gutter),
      ],
    ],
  );
}

/// The licences of one piece of software, as its makers wrote them.
class LicenseScreen extends StatelessWidget {
  const LicenseScreen({super.key, required this.package, required this.onBack});

  final String package;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => _LicensePage(
    title: _breakable(package),
    onBack: onBack,
    children: (licenses) => [
      for (final (index, license) in (licenses[package] ?? const <LicenseEntry>[]).indexed) ...[
        if (index > 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.x4),
            child: Divider(indent: context.gutter, endIndent: context.gutter),
          ),
        for (final paragraph in license.paragraphs) _Paragraph(paragraph),
      ],
    ],
  );
}

class _LicensePage extends ConsumerWidget {
  const _LicensePage({required this.title, required this.onBack, required this.children});

  final String title;
  final VoidCallback onBack;
  final List<Widget> Function(Map<String, List<LicenseEntry>> licenses) children;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = AppLocalizations.of(context);
    return Scaffold(
      body: TitledPage(
        title: title,
        back: BackArrow(label: texts.back, onPressed: onBack),
        children: [
          const SizedBox(height: Space.x4),
          ...switch (ref.watch(licensesProvider)) {
            AsyncValue(value: final licenses?) => children(licenses),
            AsyncError() => [StateMessage(title: texts.licenses_failed_title, body: texts.catalog_unreadable_body)],
            _ => [Center(child: Spinner(semanticLabel: texts.licenses_loading))],
          },
        ],
      ),
    );
  }
}

class _Paragraph extends StatelessWidget {
  const _Paragraph(this.paragraph);

  final LicenseParagraph paragraph;

  /// A line drawn with signs: it is as wide as the paper of its makers, and says nothing.
  static final _drawnLine = RegExp(r'[-=*_]{4,}');

  @override
  Widget build(BuildContext context) {
    final text = paragraph.text.replaceAll(_drawnLine, '').trim();
    if (text.isEmpty) return const SizedBox.shrink();
    final isCentered = paragraph.indent == LicenseParagraph.centeredIndent;
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        context.gutter + (isCentered ? 0 : paragraph.indent * Space.x4),
        0,
        context.gutter,
        Space.x3,
      ),
      child: Text(
        text,
        textAlign: isCentered ? TextAlign.center : TextAlign.start,
        style: AppText.bodySmall.copyWith(color: AppColors.of(context).pencil),
      ),
    );
  }
}

/// A name like flutter_local_notifications can go on in a second line after each of its parts.
String _breakable(String package) => package.replaceAll('_', '_\u200B');
