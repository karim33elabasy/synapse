import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:intl/intl.dart' as intl;
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_date_field.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/pay_links.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_math.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/pay_plan_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/plan_words.dart';

/// A clinic day (`yyyy-MM-dd`) as the reader's date ("12 Nov 2026").
String payDayText(BuildContext context, String day) => day.isEmpty
    ? day
    : intl.DateFormat.yMMMd(context.locale.languageCode).format(PayDay.parse(day));

/// A date field over a clinic day (`yyyy-MM-dd`).
class PayDayField extends StatefulWidget {
  const PayDayField({
    required this.day,
    required this.label,
    required this.help,
    required this.onDay,
    this.description,
    this.errorText,
    this.enabled = true,
    super.key,
  });

  final String day;
  final String label;
  final String help;
  final String? description;
  final String? errorText;
  final bool enabled;
  final ValueChanged<String> onDay;

  @override
  State<PayDayField> createState() => _PayDayFieldState();
}

class _PayDayFieldState extends State<PayDayField> {
  late final TextEditingController _c = TextEditingController(text: _text(widget.day));

  static String _text(String day) => day.isEmpty ? '' : DateInput.format(PayDay.parse(day));

  @override
  void didUpdateWidget(PayDayField old) {
    super.didUpdateWidget(old);
    final DateTime? typed = DateInput.parse(_c.text);
    if (widget.day != old.day && (typed == null || PayDay.of(typed) != widget.day)) {
      _c.text = _text(widget.day);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppDateField(
    controller: _c,
    label: widget.label,
    help: widget.help,
    description: widget.description,
    errorText: widget.errorText,
    enabled: widget.enabled,
    onDateParsed: (DateTime? d) {
      if (d != null) {
        widget.onDay(PayDay.of(d));
      }
    },
  );
}

/// 5. "From date" with its guard; "Apply to work since …" (T029); 6. the version history.
class HistorySection extends StatefulWidget {
  const HistorySection({
    required this.state,
    required this.cubit,
    required this.currency,
    super.key,
  });

  final PayPlanState state;
  final PayPlanCubit cubit;
  final CurrencyCode currency;

  @override
  State<HistorySection> createState() => _HistorySectionState();
}

class _HistorySectionState extends State<HistorySection> {
  String? _since;

  @override
  Widget build(BuildContext context) {
    final PayPlanState s = widget.state;
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final String? paid = s.lastPayout;
    final String since = _since ?? (s.plans.isEmpty ? s.draft.validFrom : s.plans.last.validFrom);
    final BackfillPreview? b = s.backfill;
    return AppSection(
      icon: AppIcons.history,
      title: DoctorPayStrings.fromTitle.tr(),
      help: DoctorPayStrings.fromHelp.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          SizedBox(
            width: 260,
            child: PayDayField(
              key: const ValueKey<String>('plan_from'),
              day: s.draft.validFrom,
              label: DoctorPayStrings.fromDate.tr(),
              help: DoctorPayStrings.fromHelp.tr(),
              enabled: widget.cubit.canEdit,
              description: paid == null
                  ? null
                  : DoctorPayStrings.fromSettled.tr(args: <String>[payDayText(context, paid)]),
              errorText: s.periodPaid ? DoctorPayStrings.errPlanPeriodPaid.tr() : null,
              onDay: widget.cubit.setValidFrom,
            ),
          ),
          if (s.plans.isNotEmpty && widget.cubit.canEdit && widget.cubit.previewBackfill != null)
            Wrap(
              spacing: AppSizes.s12,
              runSpacing: AppSizes.s12,
              crossAxisAlignment: WrapCrossAlignment.end,
              children: <Widget>[
                SizedBox(
                  width: 260,
                  child: PayDayField(
                    key: const ValueKey<String>('backfill_since'),
                    day: since,
                    label: DoctorPayStrings.backfillSince.tr(),
                    help: DoctorPayStrings.backfillHelp.tr(),
                    onDay: (String d) => setState(() => _since = d),
                  ),
                ),
                AppButton(
                  key: const ValueKey<String>('backfill_count'),
                  label: DoctorPayStrings.backfillCount.tr(),
                  variant: AppButtonVariant.secondary,
                  isLoading: s.backfillBusy && b == null,
                  onPressed: () => unawaited(widget.cubit.countBackfill(since)),
                ),
                if (b != null && b.payments > 0)
                  AppButton(
                    key: const ValueKey<String>('backfill_apply'),
                    label: DoctorPayStrings.backfillApply.counted(b.payments),
                    isLoading: s.backfillBusy,
                    onPressed: () => unawaited(widget.cubit.runBackfill()),
                  ),
              ],
            ),
          if (b != null)
            Text(
              b.payments == 0
                  ? DoctorPayStrings.backfillNone.tr(args: <String>[payDayText(context, b.fromDay)])
                  : DoctorPayStrings.backfillFound.counted(
                      b.payments,
                      args: <String>[
                        '${b.payments}',
                        payDayText(context, b.fromDay),
                        MoneyFormat.amount(Money(b.totalMinor, widget.currency)),
                      ],
                    ),
              key: const ValueKey<String>('backfill_result'),
              style: t.body.copyWith(color: c.textSecondary),
            ),
          if (s.backfilled != null)
            Text(
              DoctorPayStrings.backfillDone.counted(s.backfilled!),
              style: t.body.copyWith(color: c.success),
            ),
          if (s.plans.isNotEmpty) ...<Widget>[
            Text(
              DoctorPayStrings.historyTitle.tr(),
              style: t.bodyStrong.copyWith(color: c.textPrimary),
            ),
            for (int i = 0; i < s.plans.length; i++) _version(context, s.plans, i),
          ],
        ],
      ),
    );
  }

  Widget _version(BuildContext context, List<PayPlan> plans, int i) {
    final PayPlan p = plans[i];
    final String words = PlanWords.describe(p, widget.currency);
    final String text = i == 0
        ? DoctorPayStrings.historyFrom.tr(args: <String>[payDayText(context, p.validFrom), words])
        : DoctorPayStrings.historyRange.tr(
            args: <String>[
              payDayText(context, p.validFrom),
              payDayText(context, PayDay.add(plans[i - 1].validFrom, -1)),
              words,
            ],
          );
    return Text(
      text,
      key: ValueKey<String>('plan_version_${p.validFrom}'),
      style: context.type.body.copyWith(
        color: i == 0 ? context.colors.textPrimary : context.colors.textSecondary,
      ),
    );
  }
}
