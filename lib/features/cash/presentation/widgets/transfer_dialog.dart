import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_reason_dialog.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/domain/failures/cash_failures.dart';
import 'package:synapse/features/cash/domain/params/cash_params.dart';
import 'package:synapse/features/cash/domain/rules/cash_rules.dart';
import 'package:synapse/features/cash/presentation/cash_factory.dart';
import 'package:synapse/features/cash/presentation/cash_labels.dart';
import 'package:synapse/features/cash/presentation/manager/cash_day_cubit.dart';

/// Moves cash from this PC's drawer to the bank, the safe, the owner or a wallet (specs/006 US4).
Future<bool> showTransferDialog(BuildContext context) async {
  final CashFactory? f = readCashFactory(context);
  if (f == null || !f.canManage) {
    return false;
  }
  final String currency = await f.loadCurrency();
  if (!context.mounted) {
    return false;
  }
  final bool? done = await showDialog<bool>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (_) => BlocProvider<CashDayCubit>(
      create: (_) => f.createCubit(),
      child: TransferDialog(currency: CurrencyCode.of(currency)),
    ),
  );
  if (done == true && context.mounted) {
    AppToast.show(context, message: CashStrings.transferDone.tr(), tone: AppTone.success);
  }
  return done ?? false;
}

class TransferDialog extends StatefulWidget {
  const TransferDialog({required this.currency, super.key});

  final CurrencyCode currency;

  @override
  State<TransferDialog> createState() => _TransferDialogState();
}

class _TransferDialogState extends State<TransferDialog> {
  String? _to;
  int _amount = 0;
  String _note = '';
  Failure? _failure;
  bool _seeded = false;

  String _fmt(int minor) => MoneyFormat.amount(Money(minor, widget.currency));

  Future<void> _submit(CashDayCubit cubit, {bool confirmed = false}) async {
    final Failure? f = await cubit.makeTransfer(
      TransferParams(
        toAccountId: _to!,
        amountMinor: _amount,
        note: _note,
        confirmedOverExpected: confirmed,
      ),
    );
    if (!mounted) {
      return;
    }
    if (f is OverExpectedFailure) {
      final bool ok = await showAppConfirm(
        context,
        title: CashStrings.overTitle.tr(),
        body: CashStrings.overBody.tr(args: <String>[_fmt(f.expectedMinor)]),
        confirmLabel: CashStrings.overConfirm.tr(),
        cancelLabel: CommonStrings.cancel.tr(),
      );
      if (ok && mounted) {
        await _submit(cubit, confirmed: true);
      }
      return;
    }
    if (f == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _failure = f);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final CashDayCubit cubit = context.read<CashDayCubit>();
    final String lang = context.locale.languageCode;
    return BlocBuilder<CashDayCubit, CashDayState>(
      builder: (BuildContext context, CashDayState s) {
        _to ??= s.accounts.isEmpty ? null : s.accounts.first.id;
        final int? suggestion = s.day == null
            ? null
            : CashMath.suggestTransfer(
                expected: s.day!.expectedMinor,
                floatMinor: s.settings.floatMinor,
              );
        if (!_seeded && suggestion != null) {
          _seeded = true;
          _amount = suggestion;
        }
        final bool valid = _to != null && _amount > 0 && s.day != null;
        return AppDialog(
          title: CashStrings.transferTitle.tr(),
          body: s.accounts.isEmpty
              ? Text(CashStrings.transferNoAccounts.tr())
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSizes.s12,
                  children: <Widget>[
                    AppSegmented<String>(
                      label: CashStrings.transferTo.tr(),
                      segments: <AppSegment<String>>[
                        for (final CashAccount a in s.accounts)
                          AppSegment<String>(value: a.id, label: accountLabel(a, lang)),
                      ],
                      value: _to!,
                      onChanged: (String v) => setState(() => _to = v),
                    ),
                    AppMoneyField(
                      key: ValueKey<int>(suggestion ?? 0),
                      currency: widget.currency,
                      label: CashStrings.transferAmount.tr(),
                      autofocus: true,
                      initial: _amount == 0 ? null : Money(_amount, widget.currency),
                      onChanged: (Money? m) => setState(() => _amount = m?.minor ?? 0),
                    ),
                    AppTextField(
                      label: CashStrings.transferNote.tr(),
                      help: CashStrings.transferNoteHelp.tr(),
                      onChanged: (String v) => _note = v,
                    ),
                    if (_failure != null)
                      AppBanner(
                        message: _failure!.messageKey.tr(),
                        icon: AppIcons.error,
                        fg: c.danger,
                        bg: c.dangerSoft,
                      ),
                  ],
                ),
          actions: <Widget>[
            AppButton(
              label: CommonStrings.cancel.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => Navigator.of(context).pop(false),
            ),
            AppButton(
              key: const ValueKey<String>('transfer_confirm'),
              label: CashStrings.transferButton.tr(),
              isLoading: s.busy,
              disabledReason:
                  (s.day == null
                          ? CashStrings.transferNoDay
                          : (_to == null
                                ? CashStrings.transferPickTo
                                : CashStrings.transferNeedAmount))
                      .tr(),
              onPressed: valid ? () => _submit(cubit) : null,
            ),
          ],
        );
      },
    );
  }
}

/// Asks the owner for a reason and reverses [transfer] on today's open day.
Future<bool> reverseTransferFlow(BuildContext context, CashTransfer transfer) async {
  final CashFactory? f = readCashFactory(context);
  if (f == null || !f.canOversee) {
    return false;
  }
  final String? reason = await showAppReasonDialog(
    context,
    title: CashStrings.reverseTitle.tr(),
    presets: <String>[CashStrings.reasonMistake.tr(), CashStrings.reasonReturned.tr()],
    confirmLabel: CashStrings.reverseConfirm.tr(),
    cancelLabel: CommonStrings.cancel.tr(),
    typedLabel: CashStrings.reverseReason.tr(),
  );
  if (reason == null || !context.mounted) {
    return false;
  }
  final CashDayCubit cubit = f.createCubit();
  try {
    final Failure? fail = await cubit.reverseTransfer(
      ReverseTransferParams(transferId: transfer.id, reason: reason),
    );
    if (!context.mounted) {
      return false;
    }
    AppToast.show(
      context,
      message: (fail == null ? CashStrings.reverseDone : fail.messageKey).tr(),
      tone: fail == null ? AppTone.success : AppTone.danger,
    );
    return fail == null;
  } finally {
    await cubit.close();
  }
}
