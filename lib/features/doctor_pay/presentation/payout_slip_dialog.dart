import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/features/doctor_pay/presentation/doctor_pay_factory.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/payout_cubit.dart';

/// "Print slip" after a payout or an advance (specs/015 US3): A4 or the receipt roll, Arabic or
/// English whatever the screen shows.
Future<void> showPayoutSlipDialog(BuildContext context, DoctorPayFactory f, PayoutSaved saved) =>
    showAppDialog<void>(
      context,
      builder: (BuildContext dialogContext) => _SlipDialog(
        initialLanguage: context.locale.languageCode == 'ar' ? 'ar' : 'en',
        onPrint: (PayPrintOptions o) => f.printSlip(context, saved, o),
      ),
    );

class _SlipDialog extends StatefulWidget {
  const _SlipDialog({required this.initialLanguage, required this.onPrint});

  final String initialLanguage;
  final Future<bool> Function(PayPrintOptions options) onPrint;

  @override
  State<_SlipDialog> createState() => _SlipDialogState();
}

class _SlipDialogState extends State<_SlipDialog> {
  bool _a4 = false;
  late String _language = widget.initialLanguage;
  bool _busy = false;

  Future<void> _go({required bool save}) async {
    setState(() => _busy = true);
    final bool ok = await widget.onPrint(PayPrintOptions(language: _language, a4: _a4, save: save));
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (ok) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: DoctorPayStrings.slipTitle.tr(),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: AppSizes.s16,
        children: <Widget>[
          AppSegmented<bool>(
            key: const ValueKey<String>('slip_paper'),
            label: DoctorPayStrings.slipPaper.tr(),
            help: DoctorPayStrings.slipPaperHelp.tr(),
            segments: <AppSegment<bool>>[
              AppSegment<bool>(value: false, label: DoctorPayStrings.slipReceipt.tr()),
              AppSegment<bool>(value: true, label: DoctorPayStrings.slipA4.tr()),
            ],
            value: _a4,
            onChanged: (bool v) => setState(() => _a4 = v),
          ),
          AppSegmented<String>(
            key: const ValueKey<String>('slip_language'),
            label: DoctorPayStrings.slipLanguage.tr(),
            help: DoctorPayStrings.slipLanguageHelp.tr(),
            segments: <AppSegment<String>>[
              AppSegment<String>(value: 'ar', label: DoctorPayStrings.slipArabic.tr()),
              AppSegment<String>(value: 'en', label: DoctorPayStrings.slipEnglish.tr()),
            ],
            value: _language,
            onChanged: (String v) => setState(() => _language = v),
          ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.close.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('slip_pdf'),
          label: DoctorPayStrings.slipPdf.tr(),
          variant: AppButtonVariant.secondary,
          icon: AppIcons.download,
          onPressed: _busy ? null : () => unawaited(_go(save: true)),
        ),
        AppButton(
          key: const ValueKey<String>('slip_print'),
          label: DoctorPayStrings.slipPrint.tr(),
          icon: AppIcons.printer,
          isLoading: _busy,
          disabledReason: DoctorPayStrings.slipTitle.tr(),
          onPressed: _busy ? null : () => unawaited(_go(save: false)),
        ),
      ],
    );
  }
}
