import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_date_field.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/booking/domain/rules/doctor_choice.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/presentation/manager/doctor_today_cubit.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/absence_look.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/day_sheet_common.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';

class AbsenceTodayView extends StatefulWidget {
  const AbsenceTodayView({
    required this.state,
    required this.names,
    required this.branchNames,
    required this.onClose,
    super.key,
  });

  final DoctorTodayState state;
  final DayNames names;
  final Map<String, String> branchNames;
  final VoidCallback onClose;

  @override
  State<AbsenceTodayView> createState() => _AbsenceTodayViewState();
}

/// The reasons of the "today" flow (the absence form offers them all).
const List<DayAbsenceReason> _todayReasons = <DayAbsenceReason>[
  DayAbsenceReason.emergency,
  DayAbsenceReason.sick,
  DayAbsenceReason.other,
];

class _AbsenceTodayViewState extends State<AbsenceTodayView> {
  final TextEditingController _text = TextEditingController();
  final TextEditingController _until = TextEditingController();
  bool _pickUntil = false;

  @override
  void initState() {
    super.initState();
    _pickUntil = widget.state.untilDate != null;
  }

  @override
  void dispose() {
    _text.dispose();
    _until.dispose();
    super.dispose();
  }

  String _reasonLabel(DayAbsenceReason r) => absenceReasonLabel(r);

  /// The words written on every change ("Doctor absent – emergency").
  String _written(DoctorTodayState s) {
    final String why = s.reason == DayAbsenceReason.other || s.reasonText.trim().isNotEmpty
        ? (s.reasonText.trim().isEmpty ? _reasonLabel(s.reason) : s.reasonText.trim())
        : _reasonLabel(s.reason);
    final String out = DoctorsStrings.dayWritten.tr(args: <String>[why]);
    return out.length > 200 ? out.substring(0, 200) : out;
  }

  List<SheetChoice> _waitingChoices(DoctorTodayState s, DateTime today) => <SheetChoice>[
    for (final DoctorOption o in s.candidates)
      SheetChoice(
        '${DoctorsStrings.dayDecOtherQueue.tr()}: ${dayDoctorText(o, today)}',
        PatientDecision(kind: DecisionKind.otherDoctor, doctorId: o.doctor.id),
      ),
    SheetChoice(DoctorsStrings.dayDecHome.tr(), const PatientDecision(kind: DecisionKind.sendHome)),
  ];

  @override
  Widget build(BuildContext context) {
    final DoctorTodayCubit cubit = context.read<DoctorTodayCubit>();
    final DoctorTodayState s = widget.state;
    final AppColors c = context.colors;
    final DateTime today = cubit.now.date;
    final List<(AffectedPatient, PatientDecision?)> plan = s.plan;
    final List<(AffectedPatient, PatientDecision?)> here = <(AffectedPatient, PatientDecision?)>[
      for (final (AffectedPatient, PatientDecision?) r in plan)
        if (r.$1.isWaiting) r,
    ];
    final List<(AffectedPatient, PatientDecision?)> coming = <(AffectedPatient, PatientDecision?)>[
      for (final (AffectedPatient, PatientDecision?) r in plan)
        if (!r.$1.isWaiting) r,
    ];
    final int decided = plan.where(((AffectedPatient, PatientDecision?) r) => r.$2 != null).length;
    final bool needsText = s.reason == DayAbsenceReason.other && s.reasonText.trim().isEmpty;
    final List<SheetChoice> bookingChoices = dayBookingChoicesOf(context, s, today);
    final List<SheetChoice> waitingChoices = _waitingChoices(s, today);
    final bool ranged = s.untilDate != null;
    final String toComeLabel = (ranged ? DoctorsStrings.dayToComeRange : DoctorsStrings.dayToCome)
        .tr(args: <String>['${coming.length}']);
    return AppSideSheet(
      key: const ValueKey<String>('doctor_absence_sheet'),
      title: (s.emergency ? DoctorsStrings.dayActLeaving : DoctorsStrings.dayActAbsent).tr(),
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
              key: const ValueKey<String>('day_absence_apply'),
              label: s.affected.isEmpty
                  ? DoctorsStrings.dayApplyNone.tr()
                  : DoctorsStrings.dayApply.counted(decided),
              size: AppButtonSize.lg,
              variant: AppButtonVariant.danger,
              expand: true,
              onPressed: s.busy || needsText ? null : () => unawaited(cubit.apply(_written(s))),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          AppSegmented<DayAbsenceReason>(
            label: DoctorsStrings.dayReason.tr(),
            segments: <AppSegment<DayAbsenceReason>>[
              for (final DayAbsenceReason r in _todayReasons)
                AppSegment<DayAbsenceReason>(value: r, label: _reasonLabel(r)),
            ],
            value: s.reason,
            onChanged: cubit.setReason,
          ),
          AppTextField(
            key: const ValueKey<String>('day_absence_text'),
            controller: _text,
            label: DoctorsStrings.dayReasonText.tr(),
            optionalTag: s.reason == DayAbsenceReason.other ? null : PatientsStrings.optional.tr(),
            maxLength: 120,
            onChanged: cubit.setReasonText,
          ),
          AppSegmented<bool>(
            key: const ValueKey<String>('day_absence_how_long'),
            label: DoctorsStrings.dayHowLong.tr(),
            segments: <AppSegment<bool>>[
              AppSegment<bool>(value: false, label: DoctorsStrings.dayTodayOnly.tr()),
              AppSegment<bool>(value: true, label: DoctorsStrings.dayUntil.tr()),
            ],
            value: _pickUntil,
            onChanged: (bool v) {
              setState(() => _pickUntil = v);
              if (!v) {
                _until.clear();
                unawaited(cubit.setUntil(null));
              }
            },
          ),
          if (_pickUntil)
            AppDateField(
              key: const ValueKey<String>('day_absence_until'),
              controller: _until,
              label: DoctorsStrings.dayUntilLabel.tr(),
              help: DoctorsStrings.dayRangeTooLong.tr(),
              firstDate: DateTime.utc(today.year, today.month, today.day + 1),
              lastDate: DateTime.utc(today.year, today.month, today.day + DoctorTodayCubit.maxDays),
              onDateParsed: (DateTime? d) => unawaited(cubit.setUntil(d)),
            ),
          if (cubit.doctorBranchIds.length > 1)
            AppSegmented<bool>(
              key: const ValueKey<String>('day_absence_where'),
              label: DoctorsStrings.dayWhere.tr(),
              segments: <AppSegment<bool>>[
                AppSegment<bool>(value: false, label: DoctorsStrings.dayThisBranch.tr()),
                AppSegment<bool>(value: true, label: DoctorsStrings.dayAllBranches.tr()),
              ],
              value: s.allBranches,
              onChanged: cubit.setAllBranches,
            ),
          if (s.affected.isEmpty)
            Text(
              DoctorsStrings.dayAffectedNone.tr(),
              key: const ValueKey<String>('day_absence_none'),
              style: context.type.body.copyWith(color: c.textSecondary),
            )
          else ...<Widget>[
            Text(DoctorsStrings.dayForAll.tr(), style: context.type.subtitle),
            if (s.candidates.isEmpty)
              Text(
                DoctorsStrings.dayDoctorNone.tr(),
                style: context.type.caption.copyWith(color: c.textSecondary),
              ),
            if (s.placesLoaded && s.places.isEmpty)
              Text(
                DoctorsStrings.dayNoPlaces.tr(),
                style: context.type.caption.copyWith(color: c.textSecondary),
              ),
            if (coming.isNotEmpty)
              AppSelect<SheetChoice>(
                key: const ValueKey<String>('day_absence_all'),
                label: toComeLabel,
                items: <SheetChoice>[
                  ...bookingChoices.where(
                    (SheetChoice x) => x.decision?.kind != DecisionKind.sameDoctorLater,
                  ),
                  if (s.hasOtherDays)
                    SheetChoice(
                      DoctorsStrings.dayDecOtherSameDay.tr(),
                      const PatientDecision(kind: DecisionKind.otherDoctor),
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
            if (here.isNotEmpty)
              AppSelect<SheetChoice>(
                key: const ValueKey<String>('day_absence_all_waiting'),
                label: DoctorsStrings.dayHereNow.tr(args: <String>['${here.length}']),
                items: waitingChoices,
                labelOf: (SheetChoice x) => x.label,
                value: SheetChoice('', s.allWaiting),
                placeholder: DoctorsStrings.dayDoctorPick.tr(),
                onChanged: (SheetChoice x) => cubit.setAllWaiting(x.decision!),
              ),
            if (here.isNotEmpty) ...<Widget>[
              Text(
                DoctorsStrings.dayHereNow.tr(args: <String>['${here.length}']),
                style: context.type.subtitle,
              ),
              for (final (AffectedPatient p, PatientDecision? d) in here)
                DayPatientRow(
                  patient: p,
                  planned: dayPlanText(context, d, widget.names),
                  undecided: d == null,
                  choices: <SheetChoice>[
                    SheetChoice(DoctorsStrings.dayRowSame.tr(), null),
                    ...dayRowChoicesOf(context, s, p, waitingChoices),
                  ],
                  value: SheetChoice('', s.overrides[p.id]),
                  onChanged: (PatientDecision? x) => cubit.setOverride(p.id, x),
                ),
            ],
            if (coming.isNotEmpty) ...<Widget>[
              Text(toComeLabel, style: context.type.subtitle),
              for (final (int i, (AffectedPatient p, PatientDecision? d))
                  in coming.indexed) ...<Widget>[
                if (ranged && (i == 0 || coming[i - 1].$1.appointment.date != p.appointment.date))
                  Text(
                    AppFormat.date(DateTime.parse(p.appointment.date), context.locale.languageCode),
                    key: ValueKey<String>('day_absence_day_${p.appointment.date}'),
                    style: context.type.bodyStrong.copyWith(color: c.textSecondary),
                  ),
                DayPatientRow(
                  patient: p,
                  branch: s.allBranches ? widget.branchNames[p.appointment.branchId] : null,
                  planned: dayPlanText(context, d, widget.names),
                  undecided: d == null,
                  choices: <SheetChoice>[
                    SheetChoice(DoctorsStrings.dayRowSame.tr(), null),
                    ...dayRowChoicesOf(context, s, p, bookingChoices),
                  ],
                  value: SheetChoice('', s.overrides[p.id]),
                  onChanged: (PatientDecision? x) => cubit.setOverride(p.id, x),
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }
}
