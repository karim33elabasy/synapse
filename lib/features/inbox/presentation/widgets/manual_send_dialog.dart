import 'dart:async';

import 'package:dartz/dartz.dart' show Either, Unit;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_extras.dart';
import 'package:synapse/features/inbox/domain/rules/inbox_rules.dart';

/// **Send by hand** (the reply window has closed): the text, then WhatsApp opens on this PC with it
/// ready; back here, "Did the message go?" → **Sent** or **Has no WhatsApp**. The message is
/// recorded on this PC first, so it works offline and counts towards today's limit.
Future<void> showManualSendDialog(
  BuildContext context, {
  required String text,
  required int left,
  required Future<Either<Failure, ManualDraft>> Function(String text) start,
  required Future<Either<Failure, Unit>> Function(String messageId, {required bool sent}) finish,
}) {
  return showAppDialog<void>(
    context,
    builder: (BuildContext _) =>
        _ManualDialog(text: text, left: left, start: start, finish: finish),
  );
}

class _ManualDialog extends StatefulWidget {
  const _ManualDialog({
    required this.text,
    required this.left,
    required this.start,
    required this.finish,
  });

  final String text;
  final int left;
  final Future<Either<Failure, ManualDraft>> Function(String text) start;
  final Future<Either<Failure, Unit>> Function(String messageId, {required bool sent}) finish;

  @override
  State<_ManualDialog> createState() => _ManualDialogState();
}

class _ManualDialogState extends State<_ManualDialog> {
  late final TextEditingController _text = TextEditingController(text: widget.text);
  String? _messageId;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final Either<Failure, ManualDraft> r = await widget.start(_text.text);
    if (!mounted) {
      return;
    }
    r.fold(
      (Failure f) => setState(() {
        _busy = false;
        _error = f.messageKey.tr();
      }),
      (ManualDraft d) => setState(() {
        _busy = false;
        _messageId = d.messageId;
      }),
    );
  }

  Future<void> _finish({required bool sent}) async {
    final String? id = _messageId;
    if (id == null) {
      return;
    }
    setState(() => _busy = true);
    final Either<Failure, Unit> r = await widget.finish(id, sent: sent);
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop();
    AppToast.show(
      context,
      message: r.isLeft()
          ? InboxStrings.messageReasonOther.tr()
          : (sent ? InboxStrings.manualRecorded.tr() : InboxStrings.whatsappNone.tr()),
      tone: r.isLeft() ? AppTone.danger : AppTone.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    if (_messageId != null) {
      return AppDialog(
        title: InboxStrings.manualDidSend.tr(),
        actions: <Widget>[
          AppButton(
            key: const ValueKey<String>('manual_no_whatsapp'),
            label: InboxStrings.whatsappNone.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: _busy ? null : () => unawaited(_finish(sent: false)),
          ),
          AppButton(
            key: const ValueKey<String>('manual_sent'),
            label: InboxStrings.messageSent.tr(),
            autofocus: true,
            isLoading: _busy,
            onPressed: _busy ? null : () => unawaited(_finish(sent: true)),
            disabledReason: InboxStrings.messageQueued.tr(),
          ),
        ],
      );
    }
    return AppDialog(
      title: InboxStrings.manualTitle.tr(),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: AppSizes.s12,
        children: <Widget>[
          Text(InboxStrings.manualBody.tr()),
          AppTextField(
            key: const ValueKey<String>('manual_text'),
            controller: _text,
            kind: AppTextFieldKind.multiline,
            label: InboxStrings.manualText.tr(),
            help: InboxStrings.manualTextHelp.tr(),
            autofocus: true,
            errorText: _error,
            onChanged: (_) => setState(() {}),
          ),
          Text(
            InboxStrings.manualLeftToday.tr(args: <String>['${widget.left}']),
            style: context.type.caption.copyWith(color: c.textMuted),
          ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('manual_open'),
          label: InboxStrings.manualOpenWhatsapp.tr(),
          isLoading: _busy,
          onPressed: _busy || !InboxRules.canSend(_text.text) ? null : () => unawaited(_open()),
          disabledReason: _text.text.trim().isEmpty
              ? InboxStrings.manualTextMissing.tr()
              : InboxStrings.composerTooLong.tr(),
        ),
      ],
    );
  }
}
