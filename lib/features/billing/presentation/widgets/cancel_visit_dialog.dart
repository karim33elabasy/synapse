import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_text_field.dart';

/// "Cancel this visit?": for a visit recorded in error. Asks for a reason (at least 3 letters, kept in the audit
/// log), says what happens, and shows the server's refusal in plain words (a live invoice, offline). Resolves to
/// true once the visit is cancelled.
Future<bool> showCancelVisitDialog(
  BuildContext context, {
  required String patientName,
  required Future<Failure?> Function(String reason) onCancel,
  String? suggestedReason,
}) async {
  final bool? done = await showAppDialog<bool>(
    context,
    builder: (_) => _CancelVisitDialog(
      patientName: patientName,
      onCancel: onCancel,
      suggestedReason: suggestedReason,
    ),
  );
  return done ?? false;
}

class _CancelVisitDialog extends StatefulWidget {
  const _CancelVisitDialog({
    required this.patientName,
    required this.onCancel,
    this.suggestedReason,
  });

  final String patientName;
  final Future<Failure?> Function(String reason) onCancel;
  final String? suggestedReason;

  @override
  State<_CancelVisitDialog> createState() => _CancelVisitDialogState();
}

class _CancelVisitDialogState extends State<_CancelVisitDialog> {
  late final TextEditingController _reason = TextEditingController(text: widget.suggestedReason);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final Failure? f = await widget.onCancel(_reason.text.trim());
    if (!mounted) {
      return;
    }
    if (f == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = f.messageKey.tr();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: BillingStrings.cancelVisitTitle.tr(args: <String>[widget.patientName]),
      body: ListenableBuilder(
        listenable: _reason,
        builder: (BuildContext context, Widget? _) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: <Widget>[
            Text(BillingStrings.cancelVisitBody.tr()),
            AppTextField(
              key: const ValueKey<String>('cancel_visit_reason'),
              controller: _reason,
              autofocus: true,
              label: BillingStrings.cancelVisitReason.tr(),
              errorText: _error,
            ),
          ],
        ),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
        ),
        ListenableBuilder(
          listenable: _reason,
          builder: (BuildContext context, Widget? _) => AppButton(
            key: const ValueKey<String>('cancel_visit_confirm'),
            label: BillingStrings.cancelVisitConfirm.tr(),
            variant: AppButtonVariant.danger,
            isLoading: _busy,
            onPressed: _reason.text.trim().length < 3 ? null : _go,
          ),
        ),
      ],
    );
  }
}
