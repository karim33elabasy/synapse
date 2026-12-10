import 'dart:async';

import 'package:dartz/dartz.dart' show Either, Left, Unit;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_extras.dart';
import 'package:synapse/features/inbox/domain/rules/inbox_rules.dart';

/// **Send by hand** (the reply window has closed, or from the profile): the text, then WhatsApp
/// opens on this PC with it ready; back here, "Did the message go?" → **Sent** or **Has no
/// WhatsApp**. The message is recorded on this PC first, so it works offline and counts towards
/// today's limit. With [clinicNumberNote] (once per PC) it says that answers reach the Inbox only
/// when WhatsApp on this PC uses the clinic's number.
Future<void> showManualSendDialog(
  BuildContext context, {
  required String text,
  required int left,
  required Future<Either<Failure, ManualDraft>> Function(String text) start,
  required Future<Either<Failure, Unit>> Function(
    String messageId, {
    required bool sent,
    bool notSent,
  })
  finish,
  bool clinicNumberNote = false,
}) {
  return showAppDialog<void>(
    context,
    builder: (BuildContext _) =>
        _ManualDialog(text: text, left: left, start: start, finish: finish, note: clinicNumberNote),
  );
}

/// "Did the message go?" for a message already written to send by hand, after WhatsApp opened
/// again (the Desk's "Send by hand" line).
Future<void> showManualDidSendDialog(
  BuildContext context, {
  required String messageId,
  required Future<Either<Failure, Unit>> Function(
    String messageId, {
    required bool sent,
    bool notSent,
  })
  finish,
}) {
  return showAppDialog<void>(
    context,
    builder: (BuildContext _) => _ManualDialog(
      text: '',
      left: 0,
      start: (_) async => const Left<Failure, ManualDraft>(NotFoundFailure()),
      finish: finish,
      pendingId: messageId,
    ),
  );
}

class _ManualDialog extends StatefulWidget {
  const _ManualDialog({
    required this.text,
    required this.left,
    required this.start,
    required this.finish,
    this.note = false,
    this.pendingId,
  });

  final String text;
  final int left;

  /// Show the note about the clinic's number.
  final bool note;

  /// A message already written: straight to "Did the message go?".
  final String? pendingId;
  final Future<Either<Failure, ManualDraft>> Function(String text) start;
  final Future<Either<Failure, Unit>> Function(String messageId, {required bool sent, bool notSent})
  finish;

  @override
  State<_ManualDialog> createState() => _ManualDialogState();
}

class _ManualDialogState extends State<_ManualDialog> {
  late final TextEditingController _text = TextEditingController(text: widget.text);
  late String? _messageId = widget.pendingId;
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

  Future<void> _finish({required bool sent, bool notSent = false}) async {
    final String? id = _messageId;
    if (id == null) {
      return;
    }
    setState(() => _busy = true);
    final Either<Failure, Unit> r = await widget.finish(id, sent: sent, notSent: notSent);
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop();
    AppToast.show(
      context,
      message: r.isLeft()
          ? InboxStrings.messageReasonOther.tr()
          : (sent
                ? InboxStrings.manualRecorded.tr()
                : (notSent ? InboxStrings.manualNotSentDone.tr() : InboxStrings.whatsappNone.tr())),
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
          // Three honest answers (review A item 14): "no WhatsApp" is not the only way out.
          AppButton(
            key: const ValueKey<String>('manual_no_whatsapp'),
            label: InboxStrings.whatsappNone.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: _busy ? null : () => unawaited(_finish(sent: false)),
          ),
          AppButton(
            key: const ValueKey<String>('manual_not_sent'),
            label: InboxStrings.manualNotSent.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: _busy ? null : () => unawaited(_finish(sent: false, notSent: true)),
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
          if (widget.note)
            AppBanner(
              key: const ValueKey<String>('manual_clinic_note'),
              message: InboxStrings.manualClinicNumberNote.tr(),
              icon: AppIcons.info,
              fg: c.info,
              bg: c.infoSoft,
            ),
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
            InboxStrings.manualLeftToday.counted(widget.left),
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
