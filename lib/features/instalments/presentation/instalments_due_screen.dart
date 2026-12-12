import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/instalment_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/instalments/domain/instalments.dart';
import 'package:synapse/features/instalments/presentation/instalments_factory.dart';

enum DueFilter { overdue, week, all }

/// Which plans a filter shows, most urgent first (overdue amount, then the next day).
List<InstalmentPlan> dueRows(
  List<InstalmentPlan> plans,
  DueFilter filter, {
  required DateTime today,
  required DateTime weekEnd,
}) {
  final List<InstalmentPlan> out = plans.where((InstalmentPlan p) {
    if (p.stopped) {
      return false;
    }
    return switch (filter) {
      DueFilter.overdue => p.overdueMinor > 0,
      DueFilter.week => p.overdueMinor > 0 || p.dueBetween(today, weekEnd) > 0,
      DueFilter.all => true,
    };
  }).toList();
  out.sort((InstalmentPlan a, InstalmentPlan b) {
    final int byOver = b.overdueMinor.compareTo(a.overdueMinor);
    if (byOver != 0) {
      return byOver;
    }
    final DateTime far = DateTime.utc(9999);
    return (a.next?.instalment.dueOn ?? far).compareTo(b.next?.instalment.dueOn ?? far);
  });
  return out;
}

/// "Instalments due" (specs/032 §D): every live plan with what is overdue or falls due this week; Collect,
/// Call, WhatsApp reminder (opened for the person to send by hand, and noted on the history).
class InstalmentsDueScreen extends StatefulWidget {
  const InstalmentsDueScreen({required this.factory, this.onBack, super.key});

  final InstalmentsFactory factory;
  final VoidCallback? onBack;

  @override
  State<InstalmentsDueScreen> createState() => _InstalmentsDueScreenState();
}

class _InstalmentsDueScreenState extends State<InstalmentsDueScreen> {
  DueFilter _filter = DueFilter.week;
  late final Stream<List<InstalmentPlan>> _plans = widget.factory.data.watchAll();
  late final Future<String> _currency = widget.factory.currency();

  @override
  Widget build(BuildContext context) {
    final InstalmentsFactory f = widget.factory;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppPageHeader(
          title: InstalmentStrings.listTitle.tr(),
          help: InstalmentStrings.listHelp.tr(),
          leading: widget.onBack == null
              ? null
              : AppButton(
                  key: const ValueKey<String>('instalments_back'),
                  label: InstalmentStrings.listBack.tr(),
                  icon: AppIcons.back(context),
                  variant: AppButtonVariant.ghost,
                  onPressed: widget.onBack,
                ),
        ),
        Wrap(
          spacing: AppSizes.s8,
          children: <Widget>[
            for (final DueFilter d in DueFilter.values)
              AppChip(
                key: ValueKey<String>('instalments_filter_${d.name}'),
                label: switch (d) {
                  DueFilter.overdue => InstalmentStrings.listFilterOverdue.tr(),
                  DueFilter.week => InstalmentStrings.listFilterWeek.tr(),
                  DueFilter.all => InstalmentStrings.listFilterAll.tr(),
                },
                selected: _filter == d,
                onPressed: () => setState(() => _filter = d),
              ),
          ],
        ),
        const SizedBox(height: AppSizes.s16),
        Expanded(
          child: FutureBuilder<String>(
            future: _currency,
            builder: (BuildContext context, AsyncSnapshot<String> cur) =>
                StreamBuilder<List<InstalmentPlan>>(
                  stream: _plans,
                  builder: (BuildContext context, AsyncSnapshot<List<InstalmentPlan>> snap) {
                    final List<InstalmentPlan>? all = snap.data;
                    if (all == null) {
                      return const AppSkeleton(rows: 6);
                    }
                    return _body(context, f, all, CurrencyCode.of(cur.data ?? 'EGP'));
                  },
                ),
          ),
        ),
      ],
    );
  }

  Widget _body(
    BuildContext context,
    InstalmentsFactory f,
    List<InstalmentPlan> all,
    CurrencyCode cur,
  ) {
    final AppColors c = context.colors;
    final DateTime today = f.today();
    final DateTime weekEnd = f.weekEnd(today);
    String fmt(int m) => MoneyFormat.amount(Money(m, cur));
    final List<InstalmentPlan> live = all.where((InstalmentPlan p) => !p.stopped).toList();
    final int overdue = live.fold<int>(0, (int a, InstalmentPlan p) => a + p.overdueMinor);
    final int week = live.fold<int>(
      0,
      (int a, InstalmentPlan p) => a + p.dueBetween(today, weekEnd),
    );
    final int left = live.fold<int>(0, (int a, InstalmentPlan p) => a + p.leftMinor);
    final List<InstalmentPlan> rows = dueRows(all, _filter, today: today, weekEnd: weekEnd);
    Widget kpi(String key, String label, String help, int v, {bool danger = false}) => AppCard(
      key: ValueKey<String>(key),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s4,
        children: <Widget>[
          Tooltip(
            message: help,
            child: Text(label, style: context.type.caption.copyWith(color: c.textSecondary)),
          ),
          Text(
            fmt(v),
            style: context.type.title.copyWith(color: danger && v > 0 ? c.danger : c.textPrimary),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s12,
      children: <Widget>[
        Wrap(
          spacing: AppSizes.s12,
          runSpacing: AppSizes.s12,
          children: <Widget>[
            kpi(
              'instalments_kpi_overdue',
              InstalmentStrings.listKpiOverdue.tr(),
              InstalmentStrings.listKpiOverdueHelp.tr(),
              overdue,
              danger: true,
            ),
            kpi(
              'instalments_kpi_week',
              InstalmentStrings.listKpiWeek.tr(),
              InstalmentStrings.listKpiWeekHelp.tr(),
              week,
            ),
            kpi(
              'instalments_kpi_left',
              InstalmentStrings.listKpiLeft.tr(),
              InstalmentStrings.listKpiLeftHelp.tr(),
              left,
            ),
          ],
        ),
        Expanded(
          child: rows.isEmpty
              ? AppEmptyState(
                  key: const ValueKey<String>('instalments_empty'),
                  icon: AppIcons.check,
                  title: InstalmentStrings.listEmpty.tr(),
                  body: all.isEmpty ? InstalmentStrings.listEmptyAll.tr() : '',
                )
              : AppCard(
                  padding: EdgeInsets.zero,
                  child: ListView.separated(
                    itemCount: rows.length,
                    separatorBuilder: (_, _) => Divider(height: 1, color: c.border),
                    itemBuilder: (BuildContext context, int i) =>
                        _DueRow(plan: rows[i], factory: f, fmt: fmt),
                  ),
                ),
        ),
      ],
    );
  }
}

class _DueRow extends StatelessWidget {
  const _DueRow({required this.plan, required this.factory, required this.fmt});

  final InstalmentPlan plan;
  final InstalmentsFactory factory;
  final String Function(int) fmt;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final InstalmentsFactory f = factory;
    final InstalmentLine? next = plan.next;
    final String? phone = (plan.contactPhone ?? '').isEmpty ? null : plan.contactPhone;
    final int collect = plan.collectNowMinor;
    final String name = plan.contactName ?? '';
    return Padding(
      key: ValueKey<String>('instalments_row_${plan.id}'),
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.s16, vertical: AppSizes.s12),
      child: Wrap(
        spacing: AppSizes.s12,
        runSpacing: AppSizes.s8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          SizedBox(
            width: 220,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (f.openPatient != null)
                  AppButton(
                    key: ValueKey<String>('instalments_open_${plan.id}'),
                    label: name,
                    variant: AppButtonVariant.ghost,
                    onPressed: () => f.openPatient!(context, plan.contactId),
                  )
                else
                  Text(name, style: context.type.bodyStrong.copyWith(color: c.textPrimary)),
                Text(
                  <String>[
                    if (plan.planTitle != null) plan.planTitle!,
                    if (plan.invoiceNumber != null)
                      InstalmentStrings.cardOnInvoice.tr(args: <String>[plan.invoiceNumber!]),
                  ].join(' · '),
                  style: context.type.caption.copyWith(color: c.textSecondary),
                ),
              ],
            ),
          ),
          if (plan.overdueMinor > 0)
            AppStatusChip(
              label: InstalmentStrings.cardOverdue.tr(args: <String>[fmt(plan.overdueMinor)]),
              tone: AppTone.danger,
            ),
          if (next != null)
            Text(
              InstalmentStrings.cardNext.tr(
                args: <String>[fmt(next.leftMinor), DateInput.format(next.instalment.dueOn)],
              ),
              style: context.type.body.copyWith(color: c.textSecondary),
            ),
          if (f.canCollect && collect > 0)
            AppButton(
              key: ValueKey<String>('instalments_collect_${plan.id}'),
              label: InstalmentStrings.cardCollect.tr(args: <String>[fmt(collect)]),
              variant: AppButtonVariant.soft,
              onPressed: () => unawaited(
                f.collect(
                  context,
                  contactId: plan.contactId,
                  invoiceId: plan.invoiceId,
                  amountMinor: collect,
                  scheduleId: plan.id,
                  scheduleSeq: next?.instalment.seq,
                  dueOn: next?.instalment.dueOn,
                ),
              ),
            ),
          if (f.call != null)
            AppButton(
              key: ValueKey<String>('instalments_call_${plan.id}'),
              label: InstalmentStrings.listCall.tr(),
              variant: AppButtonVariant.ghost,
              disabledReason: phone == null ? InstalmentStrings.listNoPhone.tr() : null,
              onPressed: phone == null ? null : () => unawaited(f.call!(phone)),
            ),
          if (f.whatsapp != null && next != null)
            AppButton(
              key: ValueKey<String>('instalments_whatsapp_${plan.id}'),
              label: InstalmentStrings.listWhatsapp.tr(),
              variant: AppButtonVariant.ghost,
              disabledReason: phone == null ? InstalmentStrings.listNoPhone.tr() : null,
              onPressed: phone == null
                  ? null
                  : () async {
                      final String text = InstalmentStrings.listReminderText.tr(
                        args: <String>[
                          name,
                          fmt(collect > 0 ? collect : next.leftMinor),
                          DateInput.format(next.instalment.dueOn),
                        ],
                      );
                      await f.whatsapp!(phone, text);
                      await f.recordReminder?.call(plan.contactId, collect);
                      if (context.mounted) {
                        AppToast.show(
                          context,
                          message: InstalmentStrings.listReminded.tr(),
                          tone: AppTone.success,
                        );
                      }
                    },
            ),
        ],
      ),
    );
  }
}
