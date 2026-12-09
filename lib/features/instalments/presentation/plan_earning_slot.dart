import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning_mode.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/presentation/widgets/earning_mode_picker.dart';
import 'package:synapse/features/instalments/domain/instalments.dart';
import 'package:synapse/features/instalments/presentation/instalments_factory.dart';

/// On a treatment plan (specs/032 §E): how the doctor earns on it, in one sentence ("د. أحمد بياخد
/// 40% من كل دفعة يدفعها المريض"), and for the owner / doctors.manage the plan's terms: its earning
/// mode, a fixed fee per case, and per step another doctor (an outside surgeon) and a fixed fee.
class PlanEarningSlot extends StatefulWidget {
  const PlanEarningSlot({required this.planId, super.key});

  final String planId;

  @override
  State<PlanEarningSlot> createState() => _PlanEarningSlotState();
}

class _PlanEarningSlotState extends State<PlanEarningSlot> {
  int _round = 0;
  Future<(AgreementEarning, String)>? _data;
  int _loaded = -1;

  /// Read once per round (a save starts a new round), not on every rebuild.
  Future<(AgreementEarning, String)> _future(InstalmentsFactory f) {
    if (_loaded != _round || _data == null) {
      _loaded = _round;
      _data = _load(f);
    }
    return _data!;
  }

  Future<(AgreementEarning, String)> _load(InstalmentsFactory f) async =>
      (await f.data.earning(planId: widget.planId), await f.currency());

  @override
  Widget build(BuildContext context) {
    final InstalmentsFactory? f = readInstalmentsFactory(context);
    if (f == null || !(f.canSee || f.canSetEarningMode)) {
      return const SizedBox.shrink();
    }
    final AppColors c = context.colors;
    return FutureBuilder<(AgreementEarning, String)>(
      key: ValueKey<int>(_round),
      future: _future(f),
      builder: (BuildContext context, AsyncSnapshot<(AgreementEarning, String)> snap) {
        final (AgreementEarning, String)? d = snap.data;
        if (d == null) {
          return const SizedBox.shrink();
        }
        final (AgreementEarning e, String cur) = d;
        final EffectiveEarningMode m = e.inherited;
        return Wrap(
          key: ValueKey<String>('plan_earning_${widget.planId}'),
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            if (e.doctorName.isNotEmpty)
              Text(
                EarningModeWords.explain(
                  m.mode,
                  doctor: e.doctorName,
                  rate: EarningModeWords.rate(
                    ShareKind.of(e.shareKind),
                    e.shareValue,
                    CurrencyCode.of(cur),
                  ),
                ),
                style: context.type.caption.copyWith(color: c.textSecondary),
              ),
            if (f.canSetEarningMode)
              AppButton(
                key: ValueKey<String>('plan_pay_${widget.planId}'),
                label: DoctorPayStrings.modePlanButton.tr(),
                icon: AppIcons.wallet,
                variant: AppButtonVariant.ghost,
                onPressed: () => unawaited(_edit(context, f, e, CurrencyCode.of(cur))),
              ),
          ],
        );
      },
    );
  }

  Future<void> _edit(
    BuildContext context,
    InstalmentsFactory f,
    AgreementEarning e,
    CurrencyCode cur,
  ) async {
    final PlanEarningTerms before = await f.data.planTerms(widget.planId);
    if (!context.mounted) {
      return;
    }
    final PlanEarningTerms? after = await showAppDialog<PlanEarningTerms>(
      context,
      builder: (_) => _TermsDialog(terms: before, earning: e, currency: cur),
    );
    if (after == null || after == before || !context.mounted) {
      return;
    }
    await f.data.savePlanTerms(widget.planId, before, after);
    if (!context.mounted) {
      return;
    }
    AppToast.show(context, message: DoctorPayStrings.modeSavedPlan.tr(), tone: AppTone.success);
    setState(() => _round++);
  }
}

class _TermsDialog extends StatefulWidget {
  const _TermsDialog({required this.terms, required this.earning, required this.currency});

  final PlanEarningTerms terms;
  final AgreementEarning earning;
  final CurrencyCode currency;

  @override
  State<_TermsDialog> createState() => _TermsDialogState();
}

class _TermsDialogState extends State<_TermsDialog> {
  late PlanEarningTerms _t = widget.terms;

  Money? _money(int? minor) => minor == null ? null : Money(minor, widget.currency);

  @override
  Widget build(BuildContext context) {
    final AgreementEarning e = widget.earning;
    // What the plan inherits: the doctor's setting, then the clinic's (the agreement, when it sets
    // one, still comes first).
    final EffectiveEarningMode up = EarningModes.resolve(
      hasStepFee: e.hasStepFee,
      doctor: e.doctor,
      clinic: e.clinic,
    );
    final EffectiveEarningMode now = EarningModes.resolve(
      hasStepFee: e.hasStepFee,
      agreement: e.agreement,
      plan: _t.mode,
      doctor: e.doctor,
      clinic: e.clinic,
    );
    final List<String?> doctors = <String?>[null, ..._t.doctors.keys];
    return AppDialog(
      title: DoctorPayStrings.modePlanTitle.tr(),
      body: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 520),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s16,
            children: <Widget>[
              EarningModePicker(
                key: const ValueKey<String>('plan_terms_mode'),
                label: DoctorPayStrings.modePlanMode.tr(),
                help: DoctorPayStrings.modeHelp.tr(),
                value: _t.mode,
                inherited: up,
                explanation: e.doctorName.isEmpty
                    ? null
                    : EarningModeWords.explain(
                        now.mode,
                        doctor: e.doctorName,
                        rate: EarningModeWords.rate(
                          ShareKind.of(e.shareKind),
                          e.shareValue,
                          widget.currency,
                        ),
                      ),
                onChanged: (EarningMode? m) => setState(() => _t = _t.copyWith(mode: () => m)),
              ),
              AppMoneyField(
                key: const ValueKey<String>('plan_terms_case_fee'),
                currency: widget.currency,
                initial: _money(_t.caseFeeMinor),
                label: DoctorPayStrings.modeCaseFee.tr(),
                onChanged: (Money? v) =>
                    setState(() => _t = _t.copyWith(caseFeeMinor: () => v?.minor)),
              ),
              if (_t.steps.isNotEmpty)
                Text(DoctorPayStrings.modeSteps.tr(), style: context.type.bodyStrong),
              for (int i = 0; i < _t.steps.length; i++)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSizes.s8,
                  children: <Widget>[
                    Text(_t.steps[i].name, style: context.type.body),
                    Row(
                      spacing: AppSizes.s12,
                      children: <Widget>[
                        Expanded(
                          child: AppSelect<String?>(
                            key: ValueKey<String>('plan_terms_doctor_$i'),
                            items: doctors,
                            labelOf: (String? id) => id == null
                                ? DoctorPayStrings.modePlanDoctor.tr()
                                : (_t.doctors[id] ?? ''),
                            value: _t.steps[i].doctorId,
                            placeholder: DoctorPayStrings.modePlanDoctor.tr(),
                            label: DoctorPayStrings.modeStepDoctor.tr(),
                            onChanged: (String? id) =>
                                setState(() => _setStep(i, doctor: () => id)),
                          ),
                        ),
                        Expanded(
                          child: AppMoneyField(
                            key: ValueKey<String>('plan_terms_fee_$i'),
                            currency: widget.currency,
                            initial: _money(_t.steps[i].feeMinor),
                            label: DoctorPayStrings.modeStepFee.tr(),
                            onChanged: (Money? v) =>
                                setState(() => _setStep(i, fee: () => v?.minor)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('plan_terms_save'),
          label: DoctorPayStrings.modeSave.tr(),
          onPressed: () => Navigator.of(context).pop(_t),
        ),
      ],
    );
  }

  void _setStep(int i, {String? Function()? doctor, int? Function()? fee}) {
    final List<PlanStepTerms> steps = List<PlanStepTerms>.of(_t.steps);
    steps[i] = steps[i].copyWith(doctorId: doctor, feeMinor: fee);
    _t = _t.copyWith(steps: steps);
  }
}
