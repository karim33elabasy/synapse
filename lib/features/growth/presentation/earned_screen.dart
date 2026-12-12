import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_table.dart';
import 'package:synapse/core/widgets/app_value_mark.dart';
import 'package:synapse/features/growth/domain/entities/earned_summary.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/rules/periods.dart';
import 'package:synapse/features/growth/presentation/manager/earned_months_cubit.dart';
import 'package:synapse/features/growth/presentation/widgets/earned_people_sheet.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_format.dart';

/// "Synapse earned you › detail" (`/reports/growth/earned`, specs/019 T018, FR-016): the months since the start
/// with the three parts, what was spent and the figure after it; a month opens its people (name, part, source,
/// counted payments and refunds, "also"), each opening the profile. `reports.money_ads` only. Needs an
/// [EarnedMonthsCubit].
class EarnedScreen extends StatelessWidget {
  const EarnedScreen({
    required this.today,
    required this.currency,
    required this.onOpenPerson,
    super.key,
  });

  final DateTime today;
  final String currency;
  final ValueChanged<String> onOpenPerson;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppPageHeader(
          title: GrowthStrings.earnedTitle.tr(),
          subtitle: GrowthStrings.cardSentence.tr(),
          help: GrowthStrings.earnedMonthsHelp.tr(),
        ),
        Expanded(
          child: BlocBuilder<EarnedMonthsCubit, EarnedMonthsState>(
            builder: (BuildContext context, EarnedMonthsState s) {
              final List<EarnedMonth>? months = s.months;
              if (months == null) {
                if (s.failure != null) {
                  return AppErrorState(
                    message: GrowthStrings.errorTitle.tr(),
                    retryLabel: GrowthStrings.errorRetry.tr(),
                    onRetry: context.read<EarnedMonthsCubit>().retry,
                  );
                }
                return const AppSkeleton(rows: 6);
              }
              if (months.isEmpty) {
                return AppEmptyState(
                  key: const ValueKey<String>('growth_earned_months_empty'),
                  icon: AppIcons.calendar,
                  title: GrowthStrings.startsWhenConnected.tr(),
                );
              }
              return _table(context, months);
            },
          ),
        ),
      ],
    );
  }

  GrowthPeriod _periodOf(EarnedMonth m) {
    final DateTime end = GrowthPeriods.monthEnd(m.month);
    return GrowthPeriod(from: m.month, to: end.isAfter(today) ? today : end);
  }

  Widget _table(BuildContext context, List<EarnedMonth> months) {
    final String lang = context.locale.languageCode;
    String money(int v) => GrowthFormat.money(v, currency);
    Widget num(String text) => Text(text, textDirection: TextDirection.ltr);
    AppTableColumn<EarnedMonth> part(String label, EarnedPart p) => AppTableColumn<EarnedMonth>(
      label: label.tr(),
      endAligned: true,
      cell: (_, EarnedMonth m) => num(money(m.summary.part(p).amountMinor)),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizes.s16),
      child: AppTable<EarnedMonth>(
        key: const ValueKey<String>('growth_earned_months'),
        items: months,
        idOf: (EarnedMonth m) => m.month.toIso8601String(),
        onOpen: (EarnedMonth m) => EarnedPeopleSheet.show(
          context,
          title: GrowthStrings.earnedPeopleOf.tr(args: <String>[GrowthFormat.month(m.month, lang)]),
          people: context.read<EarnedMonthsCubit>().people(_periodOf(m)),
          currency: currency,
          onOpenPerson: onOpenPerson,
        ),
        columns: <AppTableColumn<EarnedMonth>>[
          AppTableColumn<EarnedMonth>(
            label: GrowthStrings.earnedMonth.tr(),
            flex: 2,
            cell: (_, EarnedMonth m) => Wrap(
              spacing: AppSizes.s8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text(GrowthFormat.month(m.month, lang)),
                if (!m.fromServer)
                  AppValueMark(
                    label: GrowthStrings.earnedFromPc.tr(),
                    icon: AppIcons.syncOffline,
                    tone: AppTone.info,
                    help: GrowthStrings.earnedFromPcHelp.tr(),
                  ),
              ],
            ),
          ),
          part(GrowthStrings.partAds, EarnedPart.ads),
          part(GrowthStrings.partFlows, EarnedPart.flowsNew),
          part(GrowthStrings.partBack, EarnedPart.broughtBack),
          AppTableColumn<EarnedMonth>(
            label: GrowthStrings.earnedTotal.tr(),
            endAligned: true,
            cell: (_, EarnedMonth m) => num(
              '${money(m.summary.totalMinor)} · ${GrowthStrings.cardPeople.counted(m.summary.totalPeople)}',
            ),
          ),
          AppTableColumn<EarnedMonth>(
            label: GrowthStrings.earnedSpent.tr(),
            endAligned: true,
            cell: (_, EarnedMonth m) =>
                num(GrowthFormat.moneyOrDash(m.summary.spentMinor, currency)),
          ),
          AppTableColumn<EarnedMonth>(
            label: GrowthStrings.earnedAfter.tr(),
            endAligned: true,
            cell: (_, EarnedMonth m) =>
                num(GrowthFormat.moneyOrDash(m.summary.afterSpendMinor, currency)),
          ),
        ],
      ),
    );
  }
}
