import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/instalment_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/instalments/domain/instalments.dart';
import 'package:synapse/features/instalments/presentation/instalments_due_screen.dart';
import 'package:synapse/features/instalments/presentation/instalments_factory.dart';

/// Money at a glance › "Instalments overdue" (specs/032 §D): money already agreed that has not come in, the
/// patients most behind first with Collect, what falls due this week, and the full list. Hidden when no
/// plan is overdue or due this week. [branchId] narrows to the plans made at that branch.
class InstalmentsLeak extends StatelessWidget {
  const InstalmentsLeak({required this.factory, this.branchId, this.openList, super.key});

  final InstalmentsFactory factory;
  final String? branchId;
  final VoidCallback? openList;

  static const int listed = 5;

  @override
  Widget build(BuildContext context) {
    final InstalmentsFactory f = factory;
    return FutureBuilder<String>(
      future: f.currency(),
      builder: (BuildContext context, AsyncSnapshot<String> cur) =>
          StreamBuilder<List<InstalmentPlan>>(
            stream: f.data.watchAll(),
            builder: (BuildContext context, AsyncSnapshot<List<InstalmentPlan>> snap) {
              final CurrencyCode currency = CurrencyCode.of(cur.data ?? 'EGP');
              String fmt(int m) => MoneyFormat.amount(Money(m, currency));
              final DateTime today = f.today();
              final List<InstalmentPlan> plans = <InstalmentPlan>[
                for (final InstalmentPlan p in snap.data ?? const <InstalmentPlan>[])
                  if (branchId == null || p.branchId == branchId) p,
              ];
              final List<InstalmentPlan> over = dueRows(
                plans,
                DueFilter.overdue,
                today: today,
                weekEnd: f.weekEnd(today),
              );
              final int overdue = over.fold<int>(
                0,
                (int a, InstalmentPlan p) => a + p.overdueMinor,
              );
              final int week = plans
                  .where((InstalmentPlan p) => !p.stopped)
                  .fold<int>(
                    0,
                    (int a, InstalmentPlan p) => a + p.dueBetween(today, f.weekEnd(today)),
                  );
              if (overdue == 0 && week == 0) {
                return const SizedBox.shrink();
              }
              final AppColors c = context.colors;
              final AppTypography t = context.type;
              return AppSection(
                key: const ValueKey<String>('glance_instalments'),
                title: InstalmentStrings.glanceLeak.tr(),
                icon: AppIcons.warning,
                help: InstalmentStrings.glanceLeakHelp.tr(),
                action: openList == null
                    ? null
                    : AppButton(
                        key: const ValueKey<String>('glance_instalments_open'),
                        label: InstalmentStrings.listOpen.tr(),
                        variant: AppButtonVariant.secondary,
                        onPressed: openList,
                      ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSizes.s8,
                  children: <Widget>[
                    Text(
                      '${InstalmentStrings.cardOverdue.tr(args: <String>[fmt(overdue)])} · '
                      '${InstalmentStrings.glanceWeek.tr(args: <String>[fmt(week)])}',
                      key: const ValueKey<String>('glance_instalments_sum'),
                      style: t.bodyStrong.copyWith(color: overdue > 0 ? c.danger : c.textPrimary),
                    ),
                    for (final InstalmentPlan p in over.take(listed))
                      Row(
                        key: ValueKey<String>('glance_instalment_${p.id}'),
                        spacing: AppSizes.s12,
                        children: <Widget>[
                          Expanded(child: Text(p.contactName ?? '', style: t.body)),
                          Text(fmt(p.overdueMinor), style: t.body),
                          if (f.canCollect)
                            AppButton(
                              key: ValueKey<String>('glance_instalment_collect_${p.id}'),
                              label: InstalmentStrings.cardCollect.tr(
                                args: <String>[fmt(p.collectNowMinor)],
                              ),
                              variant: AppButtonVariant.ghost,
                              onPressed: () => unawaited(
                                f.collect(
                                  context,
                                  contactId: p.contactId,
                                  invoiceId: p.invoiceId,
                                  amountMinor: p.collectNowMinor,
                                  scheduleId: p.id,
                                  scheduleSeq: p.next?.instalment.seq,
                                  dueOn: p.next?.instalment.dueOn,
                                ),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              );
            },
          ),
    );
  }
}
