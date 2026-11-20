import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_inputs.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/pay_plan_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/widgets/pay_fields.dart';

/// 3. "A sample day" (editable) and what the doctor earns on it, line by line, worked out by the
/// same calculator as the real shares (FR-007).
class PreviewSection extends StatelessWidget {
  const PreviewSection({
    required this.state,
    required this.cubit,
    required this.currency,
    super.key,
  });

  final PayPlanState state;
  final PayPlanCubit cubit;
  final CurrencyCode currency;

  @override
  Widget build(BuildContext context) {
    final SampleSettings s = state.sample;
    final PayPreview? p = state.preview;
    String m(int minor) => MoneyFormat.amount(Money(minor, currency));
    return AppSection(
      key: const ValueKey<String>('plan_preview'),
      icon: AppIcons.receipt,
      title: DoctorPayStrings.previewTitle.tr(),
      help: DoctorPayStrings.previewHelp.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          Wrap(
            spacing: AppSizes.s12,
            runSpacing: AppSizes.s12,
            children: <Widget>[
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
              _small(
                AmountField(
                  initialMinor: s.procedureMinor,
                  currency: currency,
                  label: DoctorPayStrings.sampleProcedure.tr(),
                  help: DoctorPayStrings.sampleHelp.tr(),
                  onChanged: (int v) => cubit.setSample(s.copyWith(procedureMinor: v)),
                ),
              ),
              _small(
                AmountField(
                  initialMinor: s.labMinor,
                  currency: currency,
                  label: DoctorPayStrings.sampleLab.tr(),
                  help: DoctorPayStrings.sampleLabHelp.tr(),
                  onChanged: (int v) => cubit.setSample(s.copyWith(labMinor: v)),
                ),
              ),
              _small(
                _CountField(
                  initial: s.shifts,
                  label: DoctorPayStrings.sampleShifts.tr(),
                  help: DoctorPayStrings.sampleShiftsHelp.tr(),
                  onChanged: (int v) => cubit.setSample(s.copyWith(shifts: v)),
                ),
              ),
            ],
          ),
          if (p != null) ...<Widget>[
            _Row(
              label: DoctorPayStrings.previewCheckups.tr(
                args: <String>['${s.checkups}', m(s.checkupMinor)],
              ),
              minor: p.lines.isEmpty ? 0 : p.lines[0].shareMinor,
              currency: currency,
            ),
            _Row(
              key: const ValueKey<String>('preview_procedure'),
              label: DoctorPayStrings.previewProcedure.tr(
                args: <String>[m(s.procedureMinor), m(s.labMinor)],
              ),
              minor: p.lines.length < 2 ? 0 : p.lines[1].shareMinor,
              currency: currency,
            ),
            if (p.fixedMinor != 0)
              _Row(
                label: DoctorPayStrings.previewFixed.tr(),
                minor: p.fixedMinor,
                currency: currency,
              ),
            if (p.topUpMinor != 0)
              _Row(
                label: DoctorPayStrings.previewTopUp.tr(),
                minor: p.topUpMinor,
                currency: currency,
              ),
            _Row(
              key: const ValueKey<String>('preview_total'),
              label: DoctorPayStrings.previewTotal.tr(),
              minor: p.totalMinor,
              currency: currency,
              strong: true,
            ),
            if (p.monthlyMinor != 0)
              Text(
                DoctorPayStrings.previewMonthly.tr(args: <String>[m(p.monthlyMinor)]),
                style: context.type.caption.copyWith(color: context.colors.textSecondary),
              ),
          ],
        ],
      ),
    );
  }

  static Widget _small(Widget child) => SizedBox(width: 180, child: child);
}

class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.minor,
    required this.currency,
    this.strong = false,
    super.key,
  });

  final String label;
  final int minor;
  final CurrencyCode currency;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final AppTypography t = context.type;
    final TextStyle style = (strong ? t.bodyStrong : t.body).copyWith(
      color: context.colors.textPrimary,
    );
    return Row(
      children: <Widget>[
        Expanded(child: Text(label, style: style)),
        AppMoney(Money(minor, currency), style: t.numeric(style)),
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
  });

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
    onChanged: (String v) => widget.onChanged((int.tryParse(v.trim()) ?? 0).clamp(0, 99)),
  );
}
