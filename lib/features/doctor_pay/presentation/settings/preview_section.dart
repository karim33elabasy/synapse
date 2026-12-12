import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/basis_points.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_inputs.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_math.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/pay_plan_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/plan_words.dart';
import 'package:synapse/features/doctor_pay/presentation/widgets/pay_fields.dart';

/// 3. "Example: one working day" (review C item 6): a worked receipt. Each row shows its numbers,
/// the operation and the result, by the same calculator as the real shares (FR-007); then the
/// doctor's share beside what the clinic keeps, and a Day / Month switch for salary, month
/// guarantee and target plans. Only the inputs the plan uses are shown; nothing is saved.
class PreviewSection extends StatelessWidget {
  const PreviewSection({
    required this.state,
    required this.cubit,
    required this.currency,
    this.doctorName = '',
    super.key,
  });

  final PayPlanState state;
  final PayPlanCubit cubit;
  final CurrencyCode currency;
  final String doctorName;

  @override
  Widget build(BuildContext context) {
    final SampleSettings s = state.sample;
    final PayPreview? p = state.preview;
    final PayPlan plan = state.draft;
    String m(int minor) => MoneyFormat.amount(Money(minor, currency));
    final bool hasShare = plan.shareKind != ShareKind.none;
    final bool usesShifts =
        plan.fixedKind == PeriodKind.shift ||
        plan.fixedKind == PeriodKind.day ||
        plan.guaranteeKind == PeriodKind.shift ||
        plan.guaranteeKind == PeriodKind.day;
    final bool monthly =
        plan.fixedKind == PeriodKind.month ||
        plan.guaranteeKind == PeriodKind.month ||
        plan.hasTarget;
    final AppTypography t = context.type;
    final Color muted = context.colors.textSecondary;
    return AppSection(
      key: const ValueKey<String>('plan_preview'),
      icon: AppIcons.receipt,
      title: DoctorPayStrings.previewTitle.tr(),
      help: DoctorPayStrings.previewHelp.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  DoctorPayStrings.previewSentence.tr(
                    args: <String>[doctorName, PlanWords.describe(plan, currency)],
                  ),
                  style: t.bodyStrong.copyWith(color: context.colors.textPrimary),
                ),
              ),
              AppChip(label: DoctorPayStrings.previewBadge.tr(), icon: AppIcons.info),
            ],
          ),
          Wrap(
            spacing: AppSizes.s12,
            runSpacing: AppSizes.s12,
            children: <Widget>[
              if (hasShare) ...<Widget>[
                _small(
                  _CountField(
                    initial: s.checkups,
                    label: DoctorPayStrings.sampleCheckups.tr(),
                    help: DoctorPayStrings.sampleCheckupsHelp.tr(),
                    onChanged: (int v) => cubit.setSample(s.copyWith(checkups: v)),
                  ),
                ),
                _small(
                  AmountField(
                    initialMinor: s.checkupMinor,
                    currency: currency,
                    label: DoctorPayStrings.sampleCheckupPrice.tr(),
                    help: DoctorPayStrings.sampleHelp.tr(),
                    onChanged: (int v) => cubit.setSample(s.copyWith(checkupMinor: v)),
                  ),
                ),
                if (plan.shareKind == ShareKind.percent)
                  _small(
                    AmountField(
                      initialMinor: s.procedureMinor,
                      currency: currency,
                      label: DoctorPayStrings.sampleProcedure.tr(),
                      help: DoctorPayStrings.sampleHelp.tr(),
                      onChanged: (int v) => cubit.setSample(s.copyWith(procedureMinor: v)),
                    ),
                  ),
                if (plan.shareKind == ShareKind.percent && plan.deductExternal)
                  _small(
                    AmountField(
                      initialMinor: s.labMinor,
                      currency: currency,
                      label: DoctorPayStrings.sampleLab.tr(),
                      help: DoctorPayStrings.sampleLabHelp.tr(),
                      onChanged: (int v) => cubit.setSample(s.copyWith(labMinor: v)),
                    ),
                  ),
              ],
              if (usesShifts)
                _small(
                  _CountField(
                    initial: s.shifts,
                    label: DoctorPayStrings.sampleShifts.tr(),
                    help: DoctorPayStrings.sampleShiftsHelp.tr(),
                    onChanged: (int v) => cubit.setSample(s.copyWith(shifts: v)),
                  ),
                ),
              if (monthly && s.month)
                _small(
                  _CountField(
                    initial: s.workDays,
                    label: DoctorPayStrings.previewWorkDays.tr(),
                    help: DoctorPayStrings.previewWorkDays.tr(),
                    max: 31,
                    onChanged: (int v) => cubit.setSample(s.copyWith(workDays: v)),
                  ),
                ),
            ],
          ),
          if (monthly)
            AppSegmented<bool>(
              segments: <AppSegment<bool>>[
                AppSegment<bool>(value: false, label: DoctorPayStrings.previewDay.tr()),
                AppSegment<bool>(value: true, label: DoctorPayStrings.previewMonth.tr()),
              ],
              value: s.month,
              onChanged: (bool v) => cubit.setSample(s.copyWith(month: v)),
            ),
          if (p != null) ...<Widget>[
            if (hasShare) ...<Widget>[
              _Row(
                label: DoctorPayStrings.previewCheckups.counted(
                  s.checkups,
                  args: <String>[
                    '${s.checkups}',
                    m(s.checkupMinor),
                    m(s.checkups * s.checkupMinor),
                  ],
                ),
                formula: _rate(p.lines.isEmpty ? null : p.lines[0], s.checkups, m),
                minor: p.lines.isEmpty ? 0 : p.lines[0].shareMinor,
                currency: currency,
              ),
              if (plan.shareKind == ShareKind.percent)
                _Row(
                  key: const ValueKey<String>('preview_procedure'),
                  label: plan.deductExternal
                      ? DoctorPayStrings.previewProcedure.tr(
                          args: <String>[
                            m(s.procedureMinor),
                            m(s.labMinor),
                            m(s.procedureMinor - s.labMinor),
                          ],
                        )
                      : DoctorPayStrings.previewProcedureNoLab.tr(
                          args: <String>[m(s.procedureMinor)],
                        ),
                  formula: _rate(p.lines.length < 2 ? null : p.lines[1], 1, m),
                  minor: p.lines.length < 2 ? 0 : p.lines[1].shareMinor,
                  currency: currency,
                ),
            ],
            if (p.fixedMinor != 0)
              _Row(
                label: plan.fixedKind == PeriodKind.shift
                    ? DoctorPayStrings.previewFixed.counted(
                        s.shifts,
                        args: <String>['${s.shifts}', m(plan.fixedMinor)],
                      )
                    : DoctorPayStrings.previewFixedDay.tr(),
                minor: p.fixedMinor,
                currency: currency,
              ),
            if (p.topUpMinor != 0)
              _Row(
                label: DoctorPayStrings.previewTopUp.tr(
                  args: <String>[
                    m(p.topUpMinor + p.sharesMinor + p.fixedMinor),
                    m(p.sharesMinor + p.fixedMinor),
                  ],
                ),
                minor: p.topUpMinor,
                currency: currency,
              ),
            if (s.month && monthly)
              ..._month(cubit.calculator.month(plan, s.toDay(''), p, s.workDays), plan, m)
            else
              _totals(p.totalMinor, _income(s, plan) - p.totalMinor - _lab(s, plan)),
            if (plan.withholdingBp > 0)
              Text(
                DoctorPayStrings.previewWithholding.tr(
                  args: <String>[
                    BasisPoints.format(plan.withholdingBp),
                    m(p.totalMinor - PayMath.ratio(p.totalMinor * plan.withholdingBp, 10000)),
                  ],
                ),
                style: t.caption.copyWith(color: muted),
              ),
          ],
        ],
      ),
    );
  }

  List<Widget> _month(PayMonthPreview mo, PayPlan plan, String Function(int) m) => <Widget>[
    _Row(
      label: DoctorPayStrings.previewMonthDays.counted(
        mo.days,
        args: <String>['${mo.days}', m(mo.dayMinor)],
      ),
      minor: mo.daysMinor,
      currency: currency,
    ),
    if (mo.salaryMinor != 0)
      _Row(label: DoctorPayStrings.previewMonthly.tr(), minor: mo.salaryMinor, currency: currency),
    if (plan.hasTarget)
      _Row(
        label: mo.commissionMinor > 0
            ? DoctorPayStrings.previewTarget.tr(
                args: <String>[
                  m(mo.baseMinor),
                  m(mo.targetMinor),
                  '${BasisPoints.format(plan.shareValue)}%',
                ],
              )
            : DoctorPayStrings.previewTargetNotReached.tr(args: <String>[m(mo.targetMinor)]),
        minor: mo.commissionMinor,
        currency: currency,
      ),
    if (mo.topUpMinor != 0)
      _Row(
        label: DoctorPayStrings.previewMonthTopUp.tr(
          args: <String>[m(mo.guaranteeMinor), m(mo.totalMinor - mo.topUpMinor)],
        ),
        minor: mo.topUpMinor,
        currency: currency,
      ),
    _totals(
      mo.totalMinor,
      (_income(state.sample, plan) - _lab(state.sample, plan)) * mo.days - mo.totalMinor,
    ),
  ];

  /// What the sample patients paid in a day.
  static int _income(SampleSettings s, PayPlan plan) =>
      s.checkups * s.checkupMinor + (plan.shareKind == ShareKind.percent ? s.procedureMinor : 0);

  /// The lab the clinic pays for the sample procedure.
  static int _lab(SampleSettings s, PayPlan plan) =>
      plan.shareKind == ShareKind.percent && plan.deductExternal ? s.labMinor : 0;

  /// "→ 50% = 900", "→ 100 each = 600" or "no share on this".
  static String _rate(PreviewLine? l, int qty, String Function(int) m) {
    final PayRate? r = l?.rate;
    if (l == null || r == null || r.kind == ShareKind.none) {
      return DoctorPayStrings.previewNoShare.tr();
    }
    return r.kind == ShareKind.amount
        ? DoctorPayStrings.previewPerVisit.tr(args: <String>[m(r.value), m(l.shareMinor)])
        : DoctorPayStrings.previewRate.tr(
            args: <String>['${BasisPoints.format(r.value)}%', m(l.shareMinor)],
          );
  }

  Widget _totals(int doctorMinor, int clinicMinor) => Builder(
    builder: (BuildContext context) => Wrap(
      spacing: AppSizes.s24,
      runSpacing: AppSizes.s8,
      children: <Widget>[
        _Total(
          key: const ValueKey<String>('preview_total'),
          label: DoctorPayStrings.previewTotal.tr(),
          money: Money(doctorMinor, currency),
        ),
        _Total(
          key: const ValueKey<String>('preview_clinic'),
          label: DoctorPayStrings.previewClinicKeeps.tr(),
          help: DoctorPayStrings.previewClinicKeepsHelp.tr(),
          money: Money(clinicMinor, currency),
        ),
      ],
    ),
  );

  static Widget _small(Widget child) => SizedBox(width: 180, child: child);
}

/// One worked row: the inputs and operation, the rate under it, and the result at the end.
class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.minor,
    required this.currency,
    this.formula,
    super.key,
  });

  final String label;
  final String? formula;
  final int minor;
  final CurrencyCode currency;

  @override
  Widget build(BuildContext context) {
    final AppTypography t = context.type;
    final TextStyle style = t.body.copyWith(color: context.colors.textPrimary);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(label, style: style),
              if (formula != null)
                Text(formula!, style: t.caption.copyWith(color: context.colors.textSecondary)),
            ],
          ),
        ),
        AppMoney(Money(minor, currency), style: t.numeric(style)),
      ],
    );
  }
}

/// A big total with its label (the doctor's share, what the clinic keeps).
class _Total extends StatelessWidget {
  const _Total({required this.label, required this.money, this.help, super.key});

  final String label;
  final String? help;
  final Money money;

  @override
  Widget build(BuildContext context) {
    final AppTypography t = context.type;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: t.label.copyWith(color: context.colors.textSecondary)),
        AppMoney(money, style: t.numeric(t.title.copyWith(color: context.colors.textPrimary))),
        if (help != null)
          Text(help!, style: t.caption.copyWith(color: context.colors.textSecondary)),
      ],
    );
  }
}

/// A small whole number (0–99).
class _CountField extends StatefulWidget {
  const _CountField({
    required this.initial,
    required this.label,
    required this.help,
    required this.onChanged,
    this.max = 99,
  });

  final int max;

  final int initial;
  final String label;
  final String help;
  final ValueChanged<int> onChanged;

  @override
  State<_CountField> createState() => _CountFieldState();
}

class _CountFieldState extends State<_CountField> {
  late final TextEditingController _c = TextEditingController(text: '${widget.initial}');

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppTextField(
    controller: _c,
    kind: AppTextFieldKind.number,
    label: widget.label,
    help: widget.help,
    ltr: true,
    onChanged: (String v) => widget.onChanged((int.tryParse(v.trim()) ?? 0).clamp(0, widget.max)),
  );
}
