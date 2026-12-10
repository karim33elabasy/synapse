import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/approval_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_date_field.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/presentation/cash_labels.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_order.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_math.dart';
import 'package:synapse/features/doctor_pay/presentation/doctor_pay_factory.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/payout_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/pay_words.dart';
import 'package:synapse/features/doctor_pay/presentation/payout_slip_dialog.dart';

/// Opens the payout sheet for [doctorId] (specs/015 US3 T031; from the Money tab and the desk card).
/// [advance] opens "Give advance" (US5 T041). After a save it offers the slip.
/// [order] pays a month-end pay order (review C item 20): the amount and period come from it, and
/// the order is marked paid by the payout.
Future<void> openPayoutSheet(
  BuildContext context,
  String doctorId, {
  bool advance = false,
  PayOrder? order,
}) async {
  final DoctorPayFactory? f = readDoctorPayFactory(context);
  if (f == null || !(advance ? (f.canManage || f.askApproval != null) : f.canPay)) {
    return;
  }
  // A member who cannot see doctors' earnings pays against an approved pay order only (an advance asks first).
  if (!f.canSeeEarnings && !advance && order == null) {
    return;
  }
  final String name = await f.doctorName(doctorId);
  if (!context.mounted) {
    return;
  }
  final CurrencyCode cur = CurrencyCode.of(f.currency);
  final Future<void> Function(BuildContext)? open = f.openCashDay;
  final PayoutSaved? saved = await showAppSideSheet<PayoutSaved>(
    context,
    width: AppSizes.sheetNarrow + 60,
    builder: (_) => BlocProvider<PayoutCubit>(
      create: (_) {
        final PayoutCubit c = f.createPayoutCubit(
          doctorId,
          advance: advance,
          orderMinor: f.canSeeEarnings ? null : order?.amountMinor,
        )..start();
        if (order != null) {
          c
            ..setUpTo(order.periodTo)
            ..setAmount(order.amountMinor);
        }
        return c;
      },
      child: PayoutSheet(
        doctorName: name,
        currency: cur,
        askApproval: f.askApproval,
        onOpenDay: open == null ? null : () => open(context),
      ),
    ),
  );
  if (saved == null) {
    return;
  }
  final String? moneyId = saved.payout?.id;
  bool orderMarked = true;
  if (order != null && moneyId != null) {
    try {
      await f.markOrderPaid?.call(order.id, moneyId);
    } on Object {
      orderMarked = false;
    }
  }
  if (!context.mounted) {
    return;
  }
  if (!orderMarked) {
    // The payout is saved; only the order's "paid" mark failed. Say so, never silent (QA fix B).
    AppToast.show(context, message: DoctorPayStrings.orderNotMarked.tr(), tone: AppTone.warning);
  }
  AppToast.show(
    context,
    message: saved.payout == null
        ? DoctorPayStrings.advanceSaved.tr(args: <String>[payMoney(saved.totalMinor, cur), name])
        : DoctorPayStrings.paySaved.tr(args: <String>[payMoney(saved.totalMinor, cur), name]),
    actionLabel: DoctorPayStrings.printSlip.tr(),
    duration: const Duration(seconds: 10),
    onAction: () => unawaited(showPayoutSlipDialog(context, f, saved)),
  );
}

/// The sheet itself: pay up to, amount, the advance part, the account, withholding, Save.
class PayoutSheet extends StatefulWidget {
  const PayoutSheet({
    required this.doctorName,
    required this.currency,
    this.askApproval,
    this.onOpenDay,
    super.key,
  });

  final String doctorName;
  final CurrencyCode currency;

  /// Null: an advance by a member without `doctors.manage` cannot be asked for here.
  final AskAdvanceApproval? askApproval;

  /// Opens this PC's cash day; null when the member may not.
  final VoidCallback? onOpenDay;

  @override
  State<PayoutSheet> createState() => _PayoutSheetState();
}

class _PayoutSheetState extends State<PayoutSheet> {
  late final TextEditingController _upTo = TextEditingController(
    text: DateInput.format(PayDay.parse(context.read<PayoutCubit>().state.upTo)),
  );

  CurrencyCode get currency => widget.currency;

  AskAdvanceApproval? get askApproval => widget.askApproval;

  VoidCallback? get onOpenDay => widget.onOpenDay;

  @override
  void dispose() {
    _upTo.dispose();
    super.dispose();
  }

  String _fmt(int minor) => payMoney(minor, currency);

  String? _reason(PayoutCubit cubit) {
    final String? key = cubit.problemKey;
    if (key != null) {
      return key.tr();
    }
    if (cubit.needsApproval && askApproval == null) {
      return DoctorPayStrings.payNeedsApproval.tr();
    }
    return null;
  }

  Future<void> _save(BuildContext context) async {
    final PayoutCubit cubit = context.read<PayoutCubit>();
    if (cubit.state.busy || _reason(cubit) != null) {
      return;
    }
    String? approvalId;
    if (cubit.needsApproval) {
      approvalId = await askApproval?.call(
        context,
        advanceId: cubit.advanceId,
        branchId: cubit.branchId,
        amountMinor: cubit.advancePart,
        summary: ApprovalStrings.approvalsDoctorAdvanceOver.tr(
          args: <String>[_fmt(cubit.advancePart)],
        ),
      );
      if (approvalId == null) {
        return;
      }
    }
    final PayoutSaved? saved = await cubit.save(approvalId: approvalId);
    if (saved != null && context.mounted) {
      Navigator.of(context).pop(saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final PayoutCubit cubit = context.read<PayoutCubit>();
    return BlocBuilder<PayoutCubit, PayoutState>(
      builder: (BuildContext context, PayoutState s) {
        final AppColors c = context.colors;
        return AppSideSheet(
          title: (cubit.advanceOnly ? DoctorPayStrings.advanceTitle : DoctorPayStrings.payTitle).tr(
            args: <String>[widget.doctorName],
          ),
          closeTooltip: CommonStrings.close.tr(),
          onCloseRequested: () => Navigator.of(context).pop(),
          footer: s.loaded ? _footer(context, cubit, s) : null,
          child: !s.loaded
              ? const AppSkeleton(rows: 4)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSizes.s16,
                  children: <Widget>[
                    if (!cubit.advanceOnly) ..._dueFields(context, cubit, s),
                    AppMoneyField(
                      // Follows what is due until the amount is typed.
                      key: ValueKey<String>(
                        s.amountTouched
                            ? 'payout_amount'
                            : 'payout_amount_${s.upTo}_${cubit.dueMinor}',
                      ),
                      currency: currency,
                      initial: s.amountMinor > 0 ? Money(s.amountMinor, currency) : null,
                      label: DoctorPayStrings.payAmount.tr(),
                      help:
                          (cubit.advanceOnly
                                  ? DoctorPayStrings.advanceAmountHelp
                                  : DoctorPayStrings.payAmountHelp)
                              .tr(),
                      autofocus: true,
                      suffix: Text(
                        currency.code,
                        style: context.type.bodyStrong.copyWith(color: c.textSecondary),
                      ),
                      onChanged: (Money? m) => cubit.setAmount(m?.minor ?? 0),
                      onSubmitted: (Money? m) {
                        cubit.setAmount(m?.minor ?? 0);
                        unawaited(_save(context));
                      },
                    ),
                    if (!cubit.advanceOnly && cubit.advancePart > 0)
                      AppBanner(
                        key: const ValueKey<String>('payout_advance_part'),
                        message: DoctorPayStrings.payAdvancePart.tr(
                          args: <String>[_fmt(cubit.advancePart)],
                        ),
                        icon: AppIcons.info,
                        fg: c.warning,
                        bg: c.warningSoft,
                      ),
                    if (cubit.advancePart > 0) _instalments(cubit, s),
                    if (cubit.withholdingBp > 0 && cubit.payoutPart > 0)
                      Text(
                        DoctorPayStrings.payWithholding.tr(
                          args: <String>[
                            bpText(cubit.withholdingBp),
                            _fmt(cubit.withholdingMinor),
                            _fmt(cubit.payoutPart - cubit.withholdingMinor),
                          ],
                        ),
                        key: const ValueKey<String>('payout_withholding'),
                        style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                      ),
                    if (s.accounts.isNotEmpty) _account(context, cubit, s),
                    ..._cash(context, cubit, s),
                    if (cubit.overLimit)
                      AppBanner(
                        message: DoctorPayStrings.payOverLimit.tr(
                          args: <String>[_fmt(cubit.payoutLimitMinor ?? 0)],
                        ),
                        icon: AppIcons.warning,
                        fg: c.warning,
                        bg: c.warningSoft,
                      ),
                    if (cubit.needsApproval)
                      AppBanner(
                        key: const ValueKey<String>('payout_needs_approval'),
                        message: DoctorPayStrings.payNeedsApproval.tr(),
                        icon: AppIcons.privacy,
                        fg: c.info,
                        bg: c.infoSoft,
                      ),
                    if (s.failureKey != null)
                      AppBanner(
                        message: s.failureKey!.tr(),
                        icon: AppIcons.error,
                        fg: c.danger,
                        bg: c.dangerSoft,
                      ),
                  ],
                ),
        );
      },
    );
  }

  List<Widget> _dueFields(BuildContext context, PayoutCubit cubit, PayoutState s) {
    final AppColors c = context.colors;
    final DateTime upTo = PayDay.parse(s.upTo);
    if (cubit.orderMinor != null) {
      // Paying an approved pay order: the amount and the period come from it.
      return <Widget>[
        Text(
          DoctorPayStrings.payOrderLine.tr(
            args: <String>[_fmt(cubit.dueMinor), DateInput.format(upTo)],
          ),
          key: const ValueKey<String>('payout_due'),
          style: context.type.subtitle.copyWith(color: c.textPrimary),
        ),
      ];
    }
    return <Widget>[
      Text(
        DoctorPayStrings.payDueLine.tr(
          args: <String>[DateInput.format(upTo), _fmt(cubit.dueMinor)],
        ),
        key: const ValueKey<String>('payout_due'),
        style: context.type.subtitle.copyWith(color: c.textPrimary),
      ),
      AppDateField(
        key: const ValueKey<String>('payout_up_to'),
        controller: _upTo,
        label: DoctorPayStrings.payUpTo.tr(),
        help: DoctorPayStrings.payUpToHelp.tr(),
        lastDate: PayDay.parse(cubit.today),
        onDateParsed: (DateTime? d) {
          if (d != null) {
            cubit.setUpTo(PayDay.of(d));
          }
        },
      ),
    ];
  }

  Widget _instalments(PayoutCubit cubit, PayoutState s) => AppSelect<int>(
    key: const ValueKey<String>('payout_instalments'),
    items: List<int>.generate(24, (int i) => i + 1),
    labelOf: (int n) => '$n',
    value: s.instalments,
    onChanged: cubit.setInstalments,
    placeholder: '1',
    label: DoctorPayStrings.payInstalments.tr(),
    help: DoctorPayStrings.payInstalmentsHelp.tr(),
  );

  Widget _account(BuildContext context, PayoutCubit cubit, PayoutState s) {
    final String lang = context.locale.languageCode;
    // Null is this PC's drawer.
    final List<CashAccount?> items = <CashAccount?>[null, ...s.accounts];
    CashAccount? current;
    for (final CashAccount a in s.accounts) {
      if (a.id == s.accountId) {
        current = a;
      }
    }
    return AppSelect<CashAccount?>(
      key: const ValueKey<String>('payout_account'),
      items: items,
      labelOf: (CashAccount? a) =>
          a == null ? DoctorPayStrings.payDrawer.tr() : accountLabel(a, lang),
      value: current,
      onChanged: (CashAccount? a) => cubit.setAccount(a?.id),
      placeholder: DoctorPayStrings.payDrawer.tr(),
      label: DoctorPayStrings.payAccount.tr(),
      help: DoctorPayStrings.payAccountHelp.tr(),
    );
  }

  List<Widget> _cash(BuildContext context, PayoutCubit cubit, PayoutState s) {
    final AppColors c = context.colors;
    if (!cubit.fromDrawer) {
      return <Widget>[
        Text(
          DoctorPayStrings.payFromAccount.tr(),
          key: const ValueKey<String>('payout_from_account'),
          style: context.type.body.copyWith(color: c.textSecondary),
        ),
      ];
    }
    if (s.day == null) {
      return <Widget>[
        AppBanner(
          key: const ValueKey<String>('payout_no_day'),
          message: DoctorPayStrings.payNoDay.tr(),
          icon: AppIcons.wallet,
          fg: c.warning,
          bg: c.warningSoft,
        ),
        Text(
          DoctorPayStrings.payNoDayHint.tr(),
          style: context.type.body.copyWith(color: c.textSecondary),
        ),
        if (onOpenDay != null)
          AppButton(
            key: const ValueKey<String>('payout_open_day'),
            label: DoctorPayStrings.payOpenDay.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: onOpenDay,
          ),
      ];
    }
    final int? after = cubit.drawerAfterMinor;
    return <Widget>[
      Text(
        DoctorPayStrings.payFromDrawer.tr(),
        key: const ValueKey<String>('payout_from_drawer'),
        style: context.type.body.copyWith(color: c.textSecondary),
      ),
      if (after != null)
        Text(
          DoctorPayStrings.payCashAfter.tr(args: <String>[_fmt(after)]),
          key: const ValueKey<String>('payout_cash_after'),
          style: context.type.body.copyWith(color: after < 0 ? c.danger : c.textSecondary),
        ),
    ];
  }

  Widget _footer(BuildContext context, PayoutCubit cubit, PayoutState s) {
    final String? reason = _reason(cubit);
    final String label = cubit.needsApproval
        ? DoctorPayStrings.paySaveAsk.tr()
        : (cubit.advanceOnly ? DoctorPayStrings.advanceSave : DoctorPayStrings.paySave).tr(
            args: <String>[_fmt(s.amountMinor)],
          );
    return AppButton(
      key: const ValueKey<String>('payout_save'),
      label: label,
      expand: true,
      isLoading: s.busy,
      disabledReason: reason,
      onPressed: reason == null ? () => unawaited(_save(context)) : null,
    );
  }
}
