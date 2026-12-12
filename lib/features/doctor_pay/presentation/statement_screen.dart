import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_date_field.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_table.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_math.dart';
import 'package:synapse/features/doctor_pay/presentation/adjust_sheet.dart';
import 'package:synapse/features/doctor_pay/presentation/doctor_pay_factory.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/statement_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/pay_words.dart';
import 'package:synapse/features/doctor_pay/presentation/statement_text.dart';
import 'package:synapse/features/doctor_pay/presentation/widgets/statement_footer.dart';

/// The doctor's statement (specs/015 US4 T037, ui-contract "Statement"): the period, the plan
/// versions used and the opening balance, every line with its kind, then the totals, the closing
/// balance and what is still to come. Needs a [StatementCubit] above it.
class StatementScreen extends StatelessWidget {
  const StatementScreen({
    required this.doctorId,
    required this.doctorName,
    required this.currency,
    this.mine = false,
    this.leading,
    super.key,
  });

  final String doctorId;
  final String doctorName;
  final CurrencyCode currency;

  /// The doctor's own statement from the room: read and print only.
  final bool mine;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final StatementCubit cubit = context.read<StatementCubit>();
    final DoctorPayFactory? f = readDoctorPayFactory(context);
    return BlocBuilder<StatementCubit, StatementState>(
      builder: (BuildContext context, StatementState s) {
        final Statement? st = s.statement;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(
              overline: DoctorPayStrings.stmtHeading.tr(),
              title: doctorName,
              help: DoctorPayStrings.stmtHelp.tr(),
              leading: leading,
              primaryAction: st == null || f == null ? null : _actions(context, f, s, st),
            ),
            _PeriodBar(cubit: cubit, state: s),
            if (st != null && st.targetMinor > 0)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: AppSizes.s8),
                child: Text(
                  DoctorPayStrings.stmtTargetProgress.tr(
                    args: <String>[
                      payMoney(st.targetReachedMinor, currency),
                      payMoney(st.targetMinor, currency),
                    ],
                  ),
                  style: context.type.body.copyWith(color: context.colors.textSecondary),
                ),
              ),
            const SizedBox(height: AppSizes.s16),
            if (!s.loaded || st == null)
              const Expanded(child: AppSkeleton(rows: 6))
            else ...<Widget>[
              _opening(context, s, st),
              const SizedBox(height: AppSizes.s12),
              Expanded(child: _table(context, f, s, st)),
              const SizedBox(height: AppSizes.s12),
              StatementFooter(statement: st, currency: currency),
            ],
          ],
        );
      },
    );
  }

  Widget _actions(BuildContext context, DoctorPayFactory f, StatementState s, Statement st) {
    final String lang = context.locale.languageCode;
    return Wrap(
      spacing: AppSizes.s8,
      runSpacing: AppSizes.s8,
      children: <Widget>[
        AppButton(
          key: const ValueKey<String>('statement_print'),
          label: DoctorPayStrings.stmtPrint.tr(),
          icon: AppIcons.printer,
          variant: AppButtonVariant.secondary,
          onPressed: () =>
              unawaited(f.printStatement(context, st, PayPrintOptions(language: lang))),
        ),
        AppButton(
          key: const ValueKey<String>('statement_pdf'),
          label: DoctorPayStrings.stmtPdf.tr(),
          icon: AppIcons.download,
          variant: AppButtonVariant.secondary,
          onPressed: () =>
              unawaited(f.printStatement(context, st, PayPrintOptions(language: lang, save: true))),
        ),
        // The Excel export arrives with the Reports slice's workbook writer (T038).
        if (f.exportStatementExcel != null)
          AppButton(
            key: const ValueKey<String>('statement_excel'),
            label: DoctorPayStrings.stmtExcel.tr(),
            icon: AppIcons.download,
            variant: AppButtonVariant.secondary,
            onPressed: () => unawaited(f.exportStatementExcel!(context, st)),
          ),
        if (f.canManage && !mine)
          AppButton(
            key: const ValueKey<String>('statement_adjust'),
            label: DoctorPayStrings.stmtAdjust.tr(),
            icon: AppIcons.edit,
            variant: AppButtonVariant.secondary,
            onPressed: () => unawaited(openAdjustSheet(context, doctorId, doctorName)),
          ),
      ],
    );
  }

  Widget _opening(BuildContext context, StatementState s, Statement st) {
    final AppColors c = context.colors;
    final List<String> plans = <String>[
      for (final PayPlan p in s.plans)
        if (st.planIds.contains(p.id))
          DoctorPayStrings.stmtPlanFrom.tr(
            args: <String>[planWords(p, currency), DateInput.format(PayDay.parse(p.validFrom))],
          ),
    ];
    return AppCard(
      padding: const EdgeInsets.all(AppSizes.s16),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              plans.isEmpty ? '' : DoctorPayStrings.stmtPlans.tr(args: <String>[plans.join(' ; ')]),
              style: context.type.body.copyWith(color: c.textSecondary),
            ),
          ),
          Text(
            '${DoctorPayStrings.stmtOpening.tr()}: ${payMoney(st.openingMinor, currency)}',
            key: const ValueKey<String>('statement_opening'),
            style: context.type.numeric(context.type.bodyStrong).copyWith(color: c.textPrimary),
          ),
        ],
      ),
    );
  }

  bool _canReverse(DoctorPayFactory? f, StatementState s, StatementLine l) {
    final DoctorMoney? m = l.money;
    if (f == null || mine || m == null || m.isReversal || s.reversed.contains(m.id)) {
      return false;
    }
    return f.canManage || (f.canPay && l.kind == StatementLineKind.payout && m.paidAt == f.today());
  }

  Widget _table(BuildContext context, DoctorPayFactory? f, StatementState s, Statement st) {
    if (st.lines.isEmpty) {
      return AppEmptyState(icon: AppIcons.money, title: DoctorPayStrings.stmtEmpty.tr());
    }
    final AppColors c = context.colors;
    String m(int minor) => payMoney(minor, currency);
    Widget num(String text, {Color? color}) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.type.numeric(context.type.body).copyWith(color: color ?? c.textPrimary),
    );
    final List<(int, StatementLine)> rows = <(int, StatementLine)>[
      for (int i = 0; i < st.lines.length; i++) (i, st.lines[i]),
    ];
    return AppTable<(int, StatementLine)>(
      items: rows,
      idOf: ((int, StatementLine) r) => '${r.$1}',
      onOpen: ((int, StatementLine) r) {
        if (_canReverse(f, s, r.$2)) {
          unawaited(reverseMoneyRow(context, r.$2.money!, what: _text(s, r.$2).what));
        }
      },
      columns: <AppTableColumn<(int, StatementLine)>>[
        AppTableColumn<(int, StatementLine)>(
          label: DoctorPayStrings.colDate.tr(),
          cell: (_, (int, StatementLine) r) => num(DateInput.format(PayDay.parse(r.$2.date))),
        ),
        AppTableColumn<(int, StatementLine)>(
          label: DoctorPayStrings.colWhat.tr(),
          flex: 3,
          cell: (BuildContext context, (int, StatementLine) r) => _what(context, s, r.$2),
        ),
        AppTableColumn<(int, StatementLine)>(
          label: DoctorPayStrings.colCollected.tr(),
          endAligned: true,
          cell: (_, (int, StatementLine) r) => num(_text(s, r.$2).collected),
        ),
        AppTableColumn<(int, StatementLine)>(
          label: DoctorPayStrings.colDeductions.tr(),
          endAligned: true,
          cell: (_, (int, StatementLine) r) => num(_text(s, r.$2).deductions),
        ),
        AppTableColumn<(int, StatementLine)>(
          label: DoctorPayStrings.colRate.tr(),
          endAligned: true,
          cell: (_, (int, StatementLine) r) => num(_text(s, r.$2).rate),
        ),
        AppTableColumn<(int, StatementLine)>(
          label: DoctorPayStrings.colAmount.tr(),
          endAligned: true,
          cell: (_, (int, StatementLine) r) =>
              num(m(r.$2.amountMinor), color: r.$2.amountMinor < 0 ? c.danger : null),
        ),
        AppTableColumn<(int, StatementLine)>(
          label: DoctorPayStrings.colBalance.tr(),
          endAligned: true,
          cell: (_, (int, StatementLine) r) => num(m(r.$2.runningMinor)),
        ),
      ],
    );
  }

  StatementLineText _text(StatementState s, StatementLine l) =>
      StatementLineText.of(l, s.labels, currency);

  Widget _what(BuildContext context, StatementState s, StatementLine l) {
    final AppColors c = context.colors;
    final (IconData icon, Color color) = _look(c, l.kind);
    final StatementLineText t = _text(s, l);
    final bool reversed = l.money != null && s.reversed.contains(l.money!.id);
    return Row(
      spacing: AppSizes.s8,
      children: <Widget>[
        Icon(icon, size: AppSizes.iconDesktop, color: color),
        Flexible(
          child: Text(
            <String>[
              t.what,
              if (t.detail.isNotEmpty) t.detail,
              if (reversed) DoctorPayStrings.stmtReversed.tr(),
            ].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.type.body.copyWith(color: reversed ? c.textSecondary : c.textPrimary),
          ),
        ),
      ],
    );
  }

  static (IconData, Color) _look(AppColors c, StatementLineKind k) => switch (k) {
    StatementLineKind.share => (AppIcons.add, c.success),
    StatementLineKind.stepPay => (AppIcons.checkCircle, c.success),
    StatementLineKind.fixedFee => (AppIcons.money, c.success),
    StatementLineKind.takeBack => (AppIcons.undo, c.danger),
    StatementLineKind.costAdjust => (AppIcons.receipt, c.warning),
    StatementLineKind.shiftFixed => (AppIcons.clock, c.info),
    StatementLineKind.dayFixed || StatementLineKind.monthFixed => (AppIcons.calendar, c.info),
    StatementLineKind.guaranteeTopUp => (AppIcons.checkCircle, c.info),
    StatementLineKind.targetCommission => (AppIcons.add, c.success),
    StatementLineKind.adjustment => (AppIcons.edit, c.primary),
    StatementLineKind.payout => (AppIcons.wallet, c.textSecondary),
    StatementLineKind.advance => (AppIcons.money, c.warning),
    StatementLineKind.advanceRecovery => (AppIcons.history, c.info),
    StatementLineKind.reversal => (AppIcons.undo, c.danger),
  };
}

/// Today, This week, This month, Last month, or two dates.
class _PeriodBar extends StatefulWidget {
  const _PeriodBar({required this.cubit, required this.state});

  final StatementCubit cubit;
  final StatementState state;

  @override
  State<_PeriodBar> createState() => _PeriodBarState();
}

class _PeriodBarState extends State<_PeriodBar> {
  late final TextEditingController _from = TextEditingController(text: _show(widget.state.from));
  late final TextEditingController _to = TextEditingController(text: _show(widget.state.to));

  static String _show(String day) => DateInput.format(PayDay.parse(day));

  @override
  void didUpdateWidget(_PeriodBar old) {
    super.didUpdateWidget(old);
    if (old.state.from != widget.state.from) {
      _from.text = _show(widget.state.from);
    }
    if (old.state.to != widget.state.to) {
      _to.text = _show(widget.state.to);
    }
  }

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  void _typed() {
    final DateTime? a = DateInput.parse(_from.text);
    final DateTime? b = DateInput.parse(_to.text);
    if (a != null && b != null) {
      widget.cubit.setRange(PayDay.of(a), PayDay.of(b));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSizes.s16,
      runSpacing: AppSizes.s8,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: <Widget>[
        AppSegmented<StatementPeriod>(
          key: const ValueKey<String>('statement_period'),
          segments: <AppSegment<StatementPeriod>>[
            AppSegment<StatementPeriod>(
              value: StatementPeriod.today,
              label: DoctorPayStrings.periodToday.tr(),
            ),
            AppSegment<StatementPeriod>(
              value: StatementPeriod.week,
              label: DoctorPayStrings.periodWeek.tr(),
            ),
            AppSegment<StatementPeriod>(
              value: StatementPeriod.month,
              label: DoctorPayStrings.periodMonth.tr(),
            ),
            AppSegment<StatementPeriod>(
              value: StatementPeriod.lastMonth,
              label: DoctorPayStrings.periodLastMonth.tr(),
            ),
            AppSegment<StatementPeriod>(
              value: StatementPeriod.custom,
              label: DoctorPayStrings.periodCustom.tr(),
            ),
          ],
          value: widget.state.period,
          onChanged: widget.cubit.setPeriod,
        ),
        if (widget.state.period == StatementPeriod.custom) ...<Widget>[
          SizedBox(
            width: 180,
            child: AppDateField(
              key: const ValueKey<String>('statement_from'),
              controller: _from,
              label: DoctorPayStrings.stmtFrom.tr(),
              help: DoctorPayStrings.stmtFromHelp.tr(),
              onChanged: (_) => _typed(),
            ),
          ),
          SizedBox(
            width: 180,
            child: AppDateField(
              key: const ValueKey<String>('statement_to'),
              controller: _to,
              label: DoctorPayStrings.stmtTo.tr(),
              help: DoctorPayStrings.stmtToHelp.tr(),
              onChanged: (_) => _typed(),
            ),
          ),
        ],
      ],
    );
  }
}
