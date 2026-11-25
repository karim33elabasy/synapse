import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/report_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/features/reports/domain/specs/daily_summary.dart';
import 'package:synapse/features/reports/presentation/report_text.dart';

/// The day's figures (FR-022) as the Reports tab shows them first: income, expenses, doctors'
/// shares and net with the same day last week beside each, then income by method, patients and each
/// drawer's difference.
class TodaySummary extends StatelessWidget {
  const TodaySummary({required this.data, required this.text, super.key});

  final DailySummaryData data;
  final ReportText text;

  @override
  Widget build(BuildContext context) {
    final DailySummary a = data.current;
    final DailySummary? b = data.lastWeek;
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: <Widget>[
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            final int perRow = box.maxWidth >= 640 ? 4 : 2;
            final double w = (box.maxWidth - AppSizes.s12 * (perRow - 1)) / perRow;
            return Wrap(
              spacing: AppSizes.s12,
              runSpacing: AppSizes.s12,
              children: <Widget>[
                for (final (String, String, int, int?, bool) f
                    in <(String, String, int, int?, bool)>[
                      (
                        'summary_income',
                        ReportStrings.summaryIncome,
                        a.incomeMinor,
                        b?.incomeMinor,
                        false,
                      ),
                      (
                        'summary_expenses',
                        ReportStrings.summaryExpenses,
                        a.expensesMinor,
                        b?.expensesMinor,
                        false,
                      ),
                      (
                        'summary_doctors',
                        ReportStrings.summaryDoctors,
                        a.doctorsMinor,
                        b?.doctorsMinor,
                        false,
                      ),
                      ('summary_net', ReportStrings.summaryNet, a.netMinor, b?.netMinor, true),
                    ])
                  SizedBox(
                    width: w,
                    child: _Figure(
                      key: ValueKey<String>(f.$1),
                      label: f.$2.tr(),
                      minor: f.$3,
                      before: f.$4,
                      signed: f.$5,
                      currency: text.currency,
                    ),
                  ),
              ],
            );
          },
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSizes.s12,
          children: <Widget>[
            Expanded(
              child: _Group(
                title: ReportStrings.summaryByMethod.tr(),
                empty: ReportStrings.summaryNoIncome.tr(),
                lines: <(String, Widget)>[
                  for (final SummaryAmount m in a.byMethod)
                    (text.label(m.label), _money(context, m.amountMinor)),
                ],
              ),
            ),
            Expanded(
              child: _Group(
                title: ReportStrings.summaryPatients.tr(),
                lines: <(String, Widget)>[
                  (ReportStrings.summarySeen.tr(), _count(context, a.patientsSeen)),
                  (ReportStrings.summaryNew.tr(), _count(context, a.newPatients)),
                  (ReportStrings.summaryNoShows.tr(), _count(context, a.noShows)),
                ],
              ),
            ),
          ],
        ),
        _Group(
          title: ReportStrings.summaryDrawers.tr(),
          empty: ReportStrings.summaryNoDrawers.tr(),
          lines: <(String, Widget)>[
            for (final SummaryDrawer d in a.drawers)
              (
                '${text.label(d.drawer)} · ${text.label(d.branch)}',
                d.closed
                    ? _money(context, d.differenceMinor ?? 0, signed: true)
                    : Text(ReportStrings.dayOpen.tr(), style: t.label.copyWith(color: c.warning)),
              ),
          ],
        ),
      ],
    );
  }

  Widget _money(BuildContext context, int minor, {bool signed = false}) => AppMoney(
    Money(minor, text.currency),
    style: context.type
        .numeric(context.type.bodyStrong)
        .copyWith(color: signed && minor < 0 ? context.colors.danger : context.colors.textPrimary),
  );

  Widget _count(BuildContext context, int n) => Text(
    '$n',
    style: context.type
        .numeric(context.type.bodyStrong)
        .copyWith(color: context.colors.textPrimary),
  );
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.label,
    required this.minor,
    required this.before,
    required this.signed,
    required this.currency,
    super.key,
  });

  final String label;
  final int minor;
  final int? before;
  final bool signed;
  final CurrencyCode currency;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return AppCard(
      padding: const EdgeInsets.all(AppSizes.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s4,
        children: <Widget>[
          Text(label, style: t.label.copyWith(color: c.textSecondary)),
          AppMoney(
            Money(minor, currency),
            style: t
                .numeric(t.title)
                .copyWith(color: signed && minor < 0 ? c.danger : c.textPrimary),
          ),
          if (before != null)
            // A Wrap, not a Row: Arabic text is wider and the card is narrow.
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSizes.s4,
              children: <Widget>[
                Text(
                  ReportStrings.summaryLastWeek.tr(),
                  style: t.caption.copyWith(color: c.textMuted),
                ),
                AppMoney(
                  Money(before!, currency),
                  style: t.numeric(t.caption).copyWith(color: c.textMuted),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// A titled list of "words … value" lines.
class _Group extends StatelessWidget {
  const _Group({required this.title, required this.lines, this.empty});

  final String title;
  final List<(String, Widget)> lines;
  final String? empty;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return AppCard(
      padding: const EdgeInsets.all(AppSizes.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Text(title, style: t.label.copyWith(color: c.textSecondary)),
          if (lines.isEmpty && empty != null)
            Text(empty!, style: t.body.copyWith(color: c.textMuted)),
          for (final (String, Widget) l in lines)
            Row(
              spacing: AppSizes.s8,
              children: <Widget>[
                Expanded(
                  child: Text(
                    l.$1,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.body.copyWith(color: c.textPrimary),
                  ),
                ),
                l.$2,
              ],
            ),
        ],
      ),
    );
  }
}
