import 'package:design_system/design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/error_log.dart';
import 'package:litline/core/network/failures.dart';
import 'package:litline/features/preview/application/preview.dart';
import 'package:litline/features/preview/application/preview_token.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Asks for the token of the staff and opens the preview with it.
Future<void> showPreviewSheet(BuildContext context) => showAppSheet<void>(context, builder: (_) => const _Entry());

class _Entry extends ConsumerStatefulWidget {
  const _Entry();

  @override
  ConsumerState<_Entry> createState() => _EntryState();
}

class _EntryState extends ConsumerState<_Entry> {
  final _token = TextEditingController();
  bool _isOpening = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _recall();
  }

  @override
  void dispose() {
    _token.dispose();
    super.dispose();
  }

  Future<void> _recall() async {
    try {
      final known = await ref.read(previewTokenProvider).read();
      if (mounted && known != null && _token.text.isEmpty) _token.text = known;
    } on StorageFailure catch (failure, stack) {
      // Then it is typed.
      logError(failure, stack);
    }
  }

  Future<void> _open() async {
    if (_isOpening || _token.text.isEmpty) return;
    setState(() {
      _isOpening = true;
      _error = null;
    });
    final preview = ref.read(previewProvider.notifier);
    try {
      final loaded = await preview.load(_token.text);
      if (!mounted) return loaded.dispose();
      Navigator.pop(context);
      preview.show(loaded);
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() {
        _isOpening = false;
        _error = _reason(AppLocalizations.of(context), failure);
      });
    }
  }

  static String _reason(AppLocalizations texts, Failure failure) => switch (failure) {
    ServerFailure(status: 401) => texts.preview_token_wrong,
    OfflineFailure() || TimeoutFailure() => texts.preview_offline,
    UnsupportedSchemaFailure() => texts.catalog_update_app,
    ServerFailure() || IntegrityFailure() || StorageFailure() || CancelledFailure() => texts.preview_failed,
  };

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(texts.preview_title, style: AppText.sectionTitle.copyWith(color: colors.ink)),
        ),
        const SizedBox(height: Space.s1),
        Text(texts.preview_body, style: AppText.body.copyWith(color: colors.pencil)),
        const SizedBox(height: Space.s5),
        AppTextField(
          label: texts.preview_token,
          controller: _token,
          error: _error,
          secret: true,
          // What a token can consist of. A pasted one often brings a space or a new line along.
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[!-~]'))],
          onSubmitted: (_) => _open(),
        ),
        const SizedBox(height: Space.s5),
        AppButton(label: texts.preview_open, busyLabel: _isOpening ? texts.preview_opening : null, onPressed: _open),
      ],
    );
  }
}
