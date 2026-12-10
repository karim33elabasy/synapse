import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/rules/late_planner.dart';
import 'package:synapse/features/doctor_day/presentation/manager/doctor_today_cubit.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/day_sheet_common.dart';
import 'package:synapse/features/doctors/presentation/widgets/period_dialog.dart' show clockText;

/// "Coming late": how many minutes, the bookings that move later and the ones that no longer fit.
class LateView extends StatefulWidget {
  const LateView({required this.state, required this.names, required this.onClose, super.key});

  final DoctorTodayState state;
  final DayNames names;
  final VoidCallback onClose;

  @override
  State<LateView> createState() => _LateViewState();
}

class _LateViewState extends State<LateView> {
  static const List<int> _presets = <int>[15, 30, 45, 60];

  /// The "Other" segment.
  static const int _other = -1;

  final TextEditingController _minutes = TextEditingController();
  late bool _custom;

  @override
  void initState() {
    super.initState();
    _custom = !_presets.contains(widget.state.lateMin);
    if (_custom) {
      _minutes.text = '${widget.state.lateMin}';
    }
  }

  @override
  void dispose() {
    _minutes.dispose();
    super.dispose();
  }

  bool get _valid {
    if (!_custom) {
      return true;
    }
    final int? v = int.tryParse(_minutes.text.trim());
    return v != null && v >= 1 && v <= 600;
  }

  @override
  Widget build(BuildContext context) {
    final DoctorTodayCubit cubit = context.read<DoctorTodayCubit>();
    final DoctorTodayState s = widget.state;
    final AppColors c = context.colors;
    final DateTime today = cubit.now.date;
    final LatePlan plan = cubit.latePlan;
    final List<(AffectedPatient, PatientDecision?)> noFit = cubit.latePlanNoFit(plan);
    final int moving =
        plan.shifts.length +
        noFit.where(((AffectedPatient, PatientDecision?) r) => r.$2 != null).length;
    final List<SheetChoice> choices = dayBookingChoicesOf(context, s, today);
    final int? starts = cubit.shiftStartMin;
    return AppSideSheet(
      key: const ValueKey<String>('doctor_late_sheet'),
      title: DoctorsStrings.dayActLate.tr(),
      closeTooltip: CommonStrings.close.tr(),
      onCloseRequested: widget.onClose,
      footer: Row(
        spacing: AppSizes.s8,
        children: <Widget>[
          AppButton(
            label: CommonStrings.back.tr(),
            variant: AppButtonVariant.secondary,
            size: AppButtonSize.lg,
            onPressed: s.busy ? null : cubit.back,
          ),
          Expanded(
            child: AppButton(
              key: const ValueKey<String>('day_late_apply'),
              label: moving == 0
                  ? CommonStrings.save.tr()
                  : DoctorsStrings.dayLateApply.counted(moving),
              size: AppButtonSize.lg,
              expand: true,
              onPressed: s.busy || !_valid
                  ? null
                  : () => unawaited(
                      cubit.applyLate(
                        DoctorsStrings.dayLateWritten.tr(args: <String>['${s.lateMin}']),
                      ),
                    ),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          AppSegmented<int>(
            key: const ValueKey<String>('day_late_minutes'),
            label: DoctorsStrings.dayLateHow.tr(),
            segments: <AppSegment<int>>[
              for (final int m in _presets)
                AppSegment<int>(
                  value: m,
                  label: DoctorsStrings.dayLateMin.tr(args: <String>['$m']),
                ),
              AppSegment<int>(value: _other, label: DoctorsStrings.dayLateOther.tr()),
            ],
            value: _custom ? _other : s.lateMin,
            onChanged: (int m) {
              setState(() => _custom = m == _other);
              if (m != _other) {
                cubit.setLate(m);
              }
            },
          ),
          if (_custom)
            AppTextField(
              key: const ValueKey<String>('day_late_custom'),
              controller: _minutes,
              kind: AppTextFieldKind.number,
              label: DoctorsStrings.dayLateMinutes.tr(),
              autofocus: true,
              onChanged: (String t) {
                setState(() {});
                final int? v = int.tryParse(t.trim());
                if (v != null && v >= 1 && v <= 600) {
                  cubit.setLate(v);
                }
              },
            ),
          if (starts != null)
            Text(
              DoctorsStrings.dayLateStarts.tr(
                args: <String>[clockText((starts + s.lateMin) % (24 * 60))],
              ),
              style: context.type.body.copyWith(color: c.textSecondary),
            ),
          if (plan.shifts.isEmpty && plan.noFit.isEmpty)
            Text(
              DoctorsStrings.dayLateNone.tr(),
              key: const ValueKey<String>('day_late_none'),
              style: context.type.body.copyWith(color: c.textSecondary),
            ),
          if (plan.shifts.isNotEmpty) ...<Widget>[
            Text(
              DoctorsStrings.dayLateMoves.tr(args: <String>['${plan.shifts.length}']),
              style: context.type.subtitle,
            ),
            for (final LateShift x in plan.shifts)
              Container(
                key: ValueKey<String>('day_late_row_${x.patient.id}'),
                padding: const EdgeInsets.all(AppSizes.s12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppSizes.rMd),
                  border: Border.all(color: c.border),
                ),
                child: Row(
                  spacing: AppSizes.s8,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        x.patient.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                      ),
                    ),
                    Text(
                      DoctorsStrings.dayLateFromTo.tr(
                        args: <String>[clockText(x.fromMin), clockText(x.toMin % (24 * 60))],
                      ),
                      style: context.type.bodyStrong,
                    ),
                  ],
                ),
              ),
          ],
          if (noFit.isNotEmpty) ...<Widget>[
            Text(
              DoctorsStrings.dayLateNoFit.tr(args: <String>['${noFit.length}']),
              style: context.type.subtitle,
            ),
            Text(
              DoctorsStrings.dayLateNoFitHint.tr(),
              style: context.type.caption.copyWith(color: c.textSecondary),
            ),
            AppSelect<SheetChoice>(
              key: const ValueKey<String>('day_late_all'),
              label: DoctorsStrings.dayForAll.tr(),
              items: <SheetChoice>[
                ...choices.where(
                  (SheetChoice x) => x.decision?.kind != DecisionKind.sameDoctorLater,
                ),
                if (s.places.isNotEmpty)
                  SheetChoice(
                    DoctorsStrings.dayDecLater.tr(),
                    const PatientDecision(kind: DecisionKind.sameDoctorLater),
                  ),
              ],
              labelOf: (SheetChoice x) => x.label,
              value: SheetChoice('', s.all),
              placeholder: DoctorsStrings.dayDoctorPick.tr(),
              onChanged: (SheetChoice x) => cubit.setAll(x.decision!),
            ),
            for (final (AffectedPatient p, PatientDecision? d) in noFit)
              DayPatientRow(
                patient: p,
                planned: dayPlanText(context, d, widget.names),
                undecided: d == null,
                choices: <SheetChoice>[
                  SheetChoice(DoctorsStrings.dayRowSame.tr(), null),
                  ...choices,
                ],
                value: SheetChoice('', s.overrides[p.id]),
                onChanged: (PatientDecision? x) => cubit.setOverride(p.id, x),
              ),
          ],
        ],
      ),
    );
  }
}
