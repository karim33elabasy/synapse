import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_reason_dialog.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/presentation/doctor_pay_factory.dart';
import 'package:uuid/uuid.dart';

const Uuid _uuid = Uuid();

/// The words of a `doctor_adjust` reason in [lang].
String adjustReasonText(Reason r, String lang) =>
    r.textFor(lang) ?? 'booking.reasons.doctor_adjust.${r.code}'.tr();

/// "Adjust" on a statement (specs/015 US5 T042, `doctors.manage`): + or −, an amount and a reason.
/// No money moves; the server keeps the row in the audit trail.
Future<void> openAdjustSheet(BuildContext context, String doctorId, String doctorName) async {
  final DoctorPayFactory? f = readDoctorPayFactory(context);
  if (f == null || !f.canManage) {
    return;
  }
  final bool? saved = await showAppSideSheet<bool>(
    context,
    builder: (_) => _AdjustSheet(factory: f, doctorId: doctorId, doctorName: doctorName),
  );
  if ((saved ?? false) && context.mounted) {
    AppToast.show(context, message: DoctorPayStrings.adjSaved.tr());
  }
}

/// "Reverse" on a payout, advance or adjustment (specs/015 US5 T043): the negative row of the same
/// kind with a reason, the original's withholding, and (for a drawer row) this PC's open day.
Future<void> reverseMoneyRow(BuildContext context, DoctorMoney m, {required String what}) async {
  final DoctorPayFactory? f = readDoctorPayFactory(context);
  if (f == null || m.isReversal) {
    return;
  }
  final String lang = context.locale.languageCode;
  ({String dayId, String accountId})? drawer;
  if (m.cashDayId != null) {
    drawer = await f.openDrawer?.call();
    if (drawer == null) {
      if (context.mounted) {
        AppToast.show(context, message: DoctorPayStrings.revNeedsDay.tr(), tone: AppTone.warning);
      }
      return;
    }
  }
  if (!context.mounted) {
    return;
  }
  final String? reason = await showAppReasonDialog(
    context,
    title: DoctorPayStrings.revTitle.tr(args: <String>[what]),
    presets: <String>[
      for (final Reason r in f.adjustReasons)
        if (!r.hidden) adjustReasonText(r, lang),
    ],
    confirmLabel: DoctorPayStrings.stmtReverse.tr(),
    cancelLabel: CommonStrings.cancel.tr(),
    typedLabel: CommonStrings.reasonTyped.tr(),
  );
  if (reason == null || reason.trim().isEmpty || !context.mounted) {
    return;
  }
  final String? failure = await f.record(
    DoctorMoney(
      id: _uuid.v4(),
      doctorId: m.doctorId,
      branchId: f.branchId,
      kind: m.kind,
      amountMinor: -m.amountMinor,
      paidAt: f.today(),
      withholdingMinor: m.withholdingMinor,
      accountId: drawer?.accountId ?? m.accountId,
      cashDayId: drawer?.dayId,
      instalments: m.instalments,
      reason: reason.trim().length > 200 ? reason.trim().substring(0, 200) : reason.trim(),
      reversesId: m.id,
    ),
  );
  if (context.mounted) {
    AppToast.show(
      context,
      message: (failure ?? DoctorPayStrings.revDone).tr(),
      tone: failure == null ? AppTone.success : AppTone.danger,
    );
  }
}

class _AdjustSheet extends StatefulWidget {
  const _AdjustSheet({required this.factory, required this.doctorId, required this.doctorName});

  final DoctorPayFactory factory;
  final String doctorId;
  final String doctorName;

  @override
  State<_AdjustSheet> createState() => _AdjustSheetState();
}

class _AdjustSheetState extends State<_AdjustSheet> {
  final String _id = _uuid.v4();
  bool _plus = true;
  int _amount = 0;
  Reason? _reason;
  String _typed = '';
  bool _busy = false;
  String? _failure;

  late final CurrencyCode _cur = CurrencyCode.of(widget.factory.currency);

  String get _reasonText {
    final String typed = _typed.trim();
    if (typed.isNotEmpty) {
      return typed;
    }
    return _reason == null ? '' : adjustReasonText(_reason!, context.locale.languageCode);
  }

  String? get _problem {
    if (_amount <= 0) {
      return DoctorPayStrings.payNothing.tr();
    }
    if (_reasonText.isEmpty) {
      return DoctorPayStrings.adjNoReason.tr();
    }
    return null;
  }

  Future<void> _save() async {
    if (_busy || _problem != null) {
      return;
    }
    setState(() {
      _busy = true;
      _failure = null;
    });
    final String reason = _reasonText;
    final String? failure = await widget.factory.record(
      DoctorMoney(
        id: _id,
        doctorId: widget.doctorId,
        branchId: widget.factory.branchId,
        kind: DoctorMoneyKind.adjustment,
        amountMinor: _plus ? _amount : -_amount,
        paidAt: widget.factory.today(),
        reason: reason.length > 200 ? reason.substring(0, 200) : reason,
      ),
    );
    if (!mounted) {
      return;
    }
    if (failure == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _failure = failure;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    final String? problem = _problem;
    return AppSideSheet(
      title: DoctorPayStrings.adjTitle.tr(args: <String>[widget.doctorName]),
      closeTooltip: CommonStrings.close.tr(),
      onCloseRequested: () => Navigator.of(context).pop(),
      footer: AppButton(
        key: const ValueKey<String>('adjust_save'),
        label: DoctorPayStrings.adjSave.tr(),
        expand: true,
        isLoading: _busy,
        disabledReason: problem,
        onPressed: problem == null ? () => unawaited(_save()) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          AppSegmented<bool>(
            key: const ValueKey<String>('adjust_direction'),
            label: DoctorPayStrings.adjDirection.tr(),
            help: DoctorPayStrings.adjDirectionHelp.tr(),
            segments: <AppSegment<bool>>[
              AppSegment<bool>(value: true, label: DoctorPayStrings.adjPlus.tr()),
              AppSegment<bool>(value: false, label: DoctorPayStrings.adjMinus.tr()),
            ],
            value: _plus,
            onChanged: (bool v) => setState(() => _plus = v),
          ),
          AppMoneyField(
            key: const ValueKey<String>('adjust_amount'),
            currency: _cur,
            label: DoctorPayStrings.adjAmount.tr(),
            help: DoctorPayStrings.adjAmountHelp.tr(),
            autofocus: true,
            onChanged: (Money? m) => setState(() => _amount = m?.minor ?? 0),
          ),
          AppSelect<Reason>(
            key: const ValueKey<String>('adjust_reason'),
            items: <Reason>[
              for (final Reason r in widget.factory.adjustReasons)
                if (!r.hidden) r,
            ],
            labelOf: (Reason r) => adjustReasonText(r, lang),
            value: _reason,
            onChanged: (Reason r) => setState(() => _reason = r),
            placeholder: DoctorPayStrings.adjReason.tr(),
            label: DoctorPayStrings.adjReason.tr(),
            help: DoctorPayStrings.adjReasonHelp.tr(),
          ),
          AppTextField(
            key: const ValueKey<String>('adjust_reason_text'),
            label: DoctorPayStrings.adjOwnReason.tr(),
            help: DoctorPayStrings.adjOwnReasonHelp.tr(),
            maxLength: 200,
            onChanged: (String v) => setState(() => _typed = v),
          ),
          if (_failure != null)
            AppBanner(
              message: _failure!.tr(),
              icon: AppIcons.error,
              fg: c.danger,
              bg: c.dangerSoft,
            ),
        ],
      ),
    );
  }
}
