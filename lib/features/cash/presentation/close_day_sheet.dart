import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/domain/params/cash_params.dart';
import 'package:synapse/features/cash/domain/rules/cash_rules.dart';
import 'package:synapse/features/cash/presentation/cash_factory.dart';
import 'package:synapse/features/cash/presentation/cash_labels.dart';
import 'package:synapse/features/cash/presentation/manager/cash_day_cubit.dart';
import 'package:synapse/features/cash/presentation/widgets/count_input.dart';
import 'package:synapse/features/cash/presentation/widgets/day_expenses_lines.dart';

/// Opens the closing sheet of [day] (this PC's, or another PC's when [otherPc]: the owner). Returns the day id
/// when it was closed, null when the sheet was left.
Future<String?> showCloseDaySheet(
  BuildContext context, {
  required CashDayView day,
  bool otherPc = false,
}) async {
  final CashFactory? f = readCashFactory(context);
  if (f == null || !(otherPc ? f.canOversee : f.canManage)) {
    return null;
  }
  final String currency = await f.loadCurrency();
  if (!context.mounted) {
    return null;
  }
  return showAppSideSheet<String>(
    context,
    width: AppSizes.sheetNarrow + 80,
    builder: (_) => BlocProvider<CashDayCubit>(
      create: (_) => f.createCubit(),
      child: CloseDaySheet(
        day: day,
        currency: CurrencyCode.of(currency),
        otherPc: otherPc,
        factory: f,
      ),
    ),
  );
}

/// Count, review, done (specs/006 ui-contract "Close the day"). The count is typed before the expected amount
/// is shown (blind). Enter continues, Esc leaves.
class CloseDaySheet extends StatefulWidget {
  const CloseDaySheet({
    required this.day,
    required this.currency,
    this.otherPc = false,
    this.factory,
    super.key,
  });

  /// The cash factory, read by the caller: this sheet sits on the root navigator, outside the providers that hold it
  /// (QA2 F73 class), so it cannot read it with its own context.
  final CashFactory? factory;

  final CashDayView day;
  final CurrencyCode currency;
  final bool otherPc;

  @override
  State<CloseDaySheet> createState() => _CloseDaySheetState();
}

class _CloseDaySheetState extends State<CloseDaySheet> {
  int _step = 0;
  CountValue _count = const CountValue(totalMinor: 0);
  String _reason = '';
  final Map<String, bool> _checks = <String, bool>{};
  int _movedOut = 0;
  Failure? _failure;
  int? _differenceAtClose;
  String? _closedId;

  String _fmt(int minor) => MoneyFormat.amount(Money(minor, widget.currency));

  CashDayView _view(CashDayState s) => widget.otherPc ? widget.day : (s.day ?? widget.day);

  int get _counted => _count.totalMinor - _movedOut;

  Future<void> _close(CashDayCubit cubit, CashDayView view) async {
    final int diff = CashMath.difference(counted: _counted, expected: view.expectedMinor);
    final Failure? f = await cubit.closeDay(
      CloseDayParams(
        dayId: view.day.id,
        countedMinor: _counted,
        countDetails: _count.counts,
        differenceReason: diff == 0 ? null : _reason,
        methodChecks: _checks,
      ),
      otherPc: widget.otherPc,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _failure = f;
      if (f == null) {
        _differenceAtClose = diff;
        _closedId = view.day.id;
        _step = 2;
      }
    });
  }

  Future<void> _moveFloat(CashDayCubit cubit, int amount, String toAccount) async {
    final Failure? f = await cubit.makeTransfer(
      TransferParams(toAccountId: toAccount, amountMinor: amount, note: null),
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _failure = f;
      if (f == null) {
        _movedOut += amount;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final CashDayCubit cubit = context.read<CashDayCubit>();
    return BlocBuilder<CashDayCubit, CashDayState>(
      builder: (BuildContext context, CashDayState s) {
        final CashDayView view = _view(s);
        final AppColors c = context.colors;
        return AppSideSheet(
          title: CashStrings.closeTitle.tr(),
          closeTooltip: BillingStrings.closeSheet.tr(),
          onCloseRequested: () => Navigator.of(context).pop(_closedId),
          footer: _footer(context, cubit, s, view),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s16,
            children: <Widget>[
              _Steps(step: _step),
              if (_step == 0) ...<Widget>[
                Text(
                  CashStrings.closeCountIntro.tr(),
                  style: context.type.body.copyWith(color: c.textSecondary),
                ),
                CountInput(
                  currency: widget.currency,
                  helper: s.settings.countHelper,
                  hidden: s.settings.hiddenDenominations,
                  onChanged: (CountValue? v) =>
                      setState(() => _count = v ?? const CountValue(totalMinor: 0)),
                ),
              ] else if (_step == 1)
                ..._review(context, cubit, s, view)
              else
                ..._done(context),
              if (_failure != null)
                AppBanner(
                  message: _failure!.messageKey.tr(),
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

  List<Widget> _review(BuildContext context, CashDayCubit cubit, CashDayState s, CashDayView view) {
    final AppColors c = context.colors;
    final int expected = view.expectedMinor;
    final int diff = CashMath.difference(counted: _counted, expected: expected);
    final DifferenceLevel level = CashMath.level(
      difference: diff,
      threshold: s.settings.differenceThresholdMinor,
    );
    final AppTone tone = level == DifferenceLevel.none
        ? AppTone.success
        : level == DifferenceLevel.small
        ? AppTone.warning
        : AppTone.danger;
    final String diffLabel = diff == 0
        ? CashStrings.diffNone.tr()
        : diff < 0
        ? CashStrings.diffShort.tr(args: <String>[_fmt(-diff)])
        : CashStrings.diffOver.tr(args: <String>[_fmt(diff)]);
    final int? suggestion = widget.otherPc
        ? null
        : CashMath.suggestTransfer(expected: _counted, floatMinor: s.settings.floatMinor);
    CashAccount? owner;
    for (final CashAccount a in s.accounts) {
      if (a.kind == CashAccountKind.owner) {
        owner = a;
        break;
      }
    }
    final List<MethodTotal> others = <MethodTotal>[
      for (final MethodTotal m in view.methods)
        if (m.kind != 'cash') m,
    ];
    Widget line(String label, int minor, {bool strong = false}) => Row(
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: (strong ? context.type.bodyStrong : context.type.body).copyWith(
              color: c.textSecondary,
            ),
          ),
        ),
        Text(
          _fmt(minor),
          style: context.type
              .numeric(strong ? context.type.bodyStrong : context.type.body)
              .copyWith(color: c.textPrimary),
        ),
      ],
    );
    return <Widget>[
      line(CashStrings.reviewOpening.tr(), view.day.openingMinor),
      line(CashStrings.reviewCashIn.tr(), view.cashInMinor),
      line(CashStrings.reviewCashOut.tr(), view.cashOutMinor),
      line(CashStrings.reviewTransfers.tr(), -view.transfersMinor),
      DayExpensesLines(view: view, fmt: _fmt),
      if (view.addedMinor != 0) line(CashStrings.inMoves.tr(), view.addedMinor),
      if (view.doctorPayoutsMinor != 0)
        line(DoctorPayStrings.closingPaidToDoctors.tr(), -view.doctorPayoutsMinor),
      const Divider(),
      line(CashStrings.reviewExpected.tr(), expected, strong: true),
      line(CashStrings.reviewCounted.tr(), _counted, strong: true),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: AppStatusChip(
          key: const ValueKey<String>('diff_chip'),
          label: '${CashStrings.reviewDifference.tr()}: $diffLabel',
          tone: tone,
          icon: level == DifferenceLevel.none ? AppIcons.checkCircle : AppIcons.warning,
        ),
      ),
      if (diff != 0)
        AppTextField(
          key: const ValueKey<String>('close_reason'),
          label: CashStrings.reasonLabel.tr(),
          help: CashStrings.diffReasonNeeded.tr(),
          autofocus: true,
          onChanged: (String v) => setState(() => _reason = v),
        ),
      if (suggestion != null && owner != null)
        AppBanner(
          message: CashStrings.floatSuggest.tr(
            args: <String>[_fmt(s.settings.floatMinor ?? 0), _fmt(suggestion)],
          ),
          icon: AppIcons.info,
          fg: c.info,
          bg: c.infoSoft,
          action: AppButton(
            label: CashStrings.floatMove.tr(),
            variant: AppButtonVariant.soft,
            onPressed: s.busy ? null : () => _moveFloat(cubit, suggestion, owner!.id),
          ),
        ),
      if (others.isNotEmpty) ...<Widget>[
        Text(
          CashStrings.otherMethods.tr(),
          style: context.type.subtitle.copyWith(color: c.textPrimary),
        ),
        for (final MethodTotal m in others)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              line('${kindLabel(m.kind)} (${m.count})', m.totalMinor),
              if (s.settings.checkMethods.contains(m.kind))
                AppCheckbox(
                  value: _checks[m.methodId] ?? false,
                  label: CashStrings.matchesTick.tr(),
                  onChanged: (bool v) => setState(() => _checks[m.methodId] = v),
                ),
            ],
          ),
      ],
    ];
  }

  List<Widget> _done(BuildContext context) {
    final AppColors c = context.colors;
    return <Widget>[
      Icon(AppIcons.checkCircle, size: 48, color: c.success),
      Text(
        CashStrings.closedSummary.tr(args: <String>[_fmt(_differenceAtClose ?? 0)]),
        textAlign: TextAlign.center,
        style: context.type.title.copyWith(color: c.textPrimary),
      ),
    ];
  }

  Widget _footer(BuildContext context, CashDayCubit cubit, CashDayState s, CashDayView view) {
    final CashFactory? f = widget.factory;
    final int diff = CashMath.difference(counted: _counted, expected: view.expectedMinor);
    if (_step == 0) {
      return AppButton(
        key: const ValueKey<String>('close_continue'),
        label: CashStrings.continueBtn.tr(),
        expand: true,
        onPressed: () => setState(() => _step = 1),
      );
    }
    if (_step == 1) {
      return Row(
        spacing: AppSizes.s12,
        children: <Widget>[
          AppButton(
            label: CashStrings.back.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: () => setState(() => _step = 0),
          ),
          Expanded(
            child: AppButton(
              key: const ValueKey<String>('close_confirm'),
              label: CashStrings.closeButton.tr(),
              expand: true,
              isLoading: s.busy,
              disabledReason: CashStrings.diffReasonNeeded.tr(),
              onPressed: (diff != 0 && _reason.trim().isEmpty) ? null : () => _close(cubit, view),
            ),
          ),
        ],
      );
    }
    return Row(
      spacing: AppSizes.s12,
      children: <Widget>[
        if (f != null && _closedId != null)
          AppButton(
            label: CashStrings.printClosing.tr(),
            variant: AppButtonVariant.secondary,
            icon: AppIcons.copy,
            onPressed: () => f.printClosing(_closedId!),
          ),
        Expanded(
          child: AppButton(
            label: BillingStrings.closeSheet.tr(),
            expand: true,
            onPressed: () => Navigator.of(context).pop(_closedId),
          ),
        ),
      ],
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.step});

  final int step;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final List<String> labels = <String>[
      CashStrings.closeStepCount.tr(),
      CashStrings.closeStepReview.tr(),
      CashStrings.closeStepDone.tr(),
    ];
    return Row(
      spacing: AppSizes.s8,
      children: <Widget>[
        for (int i = 0; i < labels.length; i++)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s4,
              children: <Widget>[
                Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: i <= step ? c.primary : c.border,
                    borderRadius: BorderRadius.circular(AppSizes.rSm),
                  ),
                ),
                Text(
                  labels[i],
                  style: context.type.caption.copyWith(
                    color: i == step ? c.textPrimary : c.textSecondary,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
