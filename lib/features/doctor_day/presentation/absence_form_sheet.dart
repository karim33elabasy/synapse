import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure_text.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_date_field.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_time_field.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/rules/absence_rules.dart';
import 'package:synapse/features/doctor_day/presentation/absence_actions.dart';
import 'package:synapse/features/doctor_day/presentation/absence_flow.dart';
import 'package:synapse/features/doctor_day/presentation/manager/absence_form_cubit.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/absence_look.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/presentation/widgets/period_dialog.dart' show clockText;

/// The absence form (specs/011 US1, ui-contract "Absence form sheet"). Returns the saved absence's
/// id and how many bookings it touches, or null when closed without saving.
Future<({String absenceId, int affected})?> showAbsenceForm(
  BuildContext context, {
  required AbsenceActions actions,
  required DoctorEntity doctor,
  required String branchId,
  List<String> allBranchIds = const <String>[],
  Map<String, String> branchNames = const <String, String>{},
}) {
  return showAppSideSheet<({String absenceId, int affected})>(
    context,
    width: AppSizes.sheetWide,
    builder: (BuildContext sheet) => BlocProvider<AbsenceFormCubit>(
      create: (_) => AbsenceFormCubit(
        actions: actions,
        doctor: doctor,
        branchId: branchId,
        allBranchIds: allBranchIds,
      )..start(),
      child: AbsenceFormSheet(branchNames: branchNames),
    ),
  );
}

class AbsenceFormSheet extends StatelessWidget {
  const AbsenceFormSheet({this.branchNames = const <String, String>{}, super.key});

  final Map<String, String> branchNames;

  @override
  Widget build(BuildContext context) {
    final AbsenceFormCubit cubit = context.read<AbsenceFormCubit>();
    return BlocConsumer<AbsenceFormCubit, AbsenceFormState>(
      listenWhen: (AbsenceFormState a, AbsenceFormState b) =>
          (a.saved == null && b.saved != null) || (a.joinOffer == null && b.joinOffer != null),
      listener: (BuildContext context, AbsenceFormState s) => s.saved != null
          ? Navigator.of(context).pop(s.saved)
          : unawaited(askJoinAbsence(context, cubit, s.joinOffer!)),
      builder: (BuildContext context, AbsenceFormState s) {
        final AppColors c = context.colors;
        final DateTime today = cubit.today;
        final AbsenceDraft d = s.draft;
        final List<String> branches = cubit.doctorBranches;
        final bool someOut = branches.any((String b) => !cubit.actions.reaches(b));
        return AppSideSheet(
          key: const ValueKey<String>('absence_form_sheet'),
          title: DoctorsStrings.absFormTitle.tr(args: <String>[cubit.doctor.displayName]),
          closeTooltip: CommonStrings.close.tr(),
          onCloseRequested: () => Navigator.of(context).pop(),
          footer: AppButton(
            key: const ValueKey<String>('absence_form_save'),
            label: DoctorsStrings.absSave.tr(),
            size: AppButtonSize.lg,
            variant: AppButtonVariant.danger,
            expand: true,
            onPressed: s.canSave ? () => unawaited(cubit.save()) : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s16,
            children: <Widget>[
              if (s.failure != null)
                AppStatusChip(
                  label: s.failure!.text(context.locale.languageCode),
                  tone: AppTone.danger,
                ),
              AppSegmented<AbsenceSpan>(
                key: const ValueKey<String>('absence_form_span'),
                label: DoctorsStrings.absWhen.tr(),
                segments: <AppSegment<AbsenceSpan>>[
                  AppSegment<AbsenceSpan>(
                    value: AbsenceSpan.oneDay,
                    label: DoctorsStrings.absOneDay.tr(),
                  ),
                  AppSegment<AbsenceSpan>(
                    value: AbsenceSpan.severalDays,
                    label: DoctorsStrings.absSeveralDays.tr(),
                  ),
                  AppSegment<AbsenceSpan>(
                    value: AbsenceSpan.partOfDay,
                    label: DoctorsStrings.absPartDay.tr(),
                  ),
                ],
                value: s.span,
                onChanged: cubit.setSpan,
              ),
              _Dates(state: s, today: today),
              if (s.span == AbsenceSpan.partOfDay) _Window(state: s),
              if (branches.length > 1) ...<Widget>[
                AppSegmented<AbsenceWhere>(
                  key: const ValueKey<String>('absence_form_where'),
                  label: DoctorsStrings.absBranches.tr(),
                  segments: <AppSegment<AbsenceWhere>>[
                    AppSegment<AbsenceWhere>(
                      value: AbsenceWhere.thisBranch,
                      label: DoctorsStrings.absThisBranch.tr(),
                    ),
                    AppSegment<AbsenceWhere>(
                      value: AbsenceWhere.allBranches,
                      label: DoctorsStrings.absAllBranches.tr(),
                    ),
                    AppSegment<AbsenceWhere>(
                      value: AbsenceWhere.pick,
                      label: DoctorsStrings.absPickBranches.tr(),
                    ),
                  ],
                  value: s.where,
                  onChanged: cubit.setWhere,
                ),
                if (s.where == AbsenceWhere.pick)
                  Wrap(
                    spacing: AppSizes.s8,
                    runSpacing: AppSizes.s8,
                    children: <Widget>[
                      for (final String b in branches)
                        AppChip(
                          key: ValueKey<String>('absence_form_branch_$b'),
                          label: branchNames[b] ?? b,
                          selected: s.picked.contains(b),
                          onPressed: cubit.actions.reaches(b) ? () => cubit.togglePicked(b) : null,
                        ),
                    ],
                  ),
                if (someOut)
                  Text(
                    DoctorsStrings.absBranchOut.tr(),
                    style: context.type.caption.copyWith(color: c.textSecondary),
                  ),
              ],
              AppSegmented<DayAbsenceReason>(
                key: const ValueKey<String>('absence_form_reason'),
                label: DoctorsStrings.absReason.tr(),
                segments: <AppSegment<DayAbsenceReason>>[
                  for (final DayAbsenceReason r in DayAbsenceReason.values)
                    AppSegment<DayAbsenceReason>(value: r, label: absenceReasonLabel(r)),
                ],
                value: d.reason,
                onChanged: cubit.setReason,
              ),
              AppTextField(
                key: const ValueKey<String>('absence_form_note'),
                label: DoctorsStrings.absNote.tr(),
                optionalTag: d.reason == DayAbsenceReason.other
                    ? null
                    : PatientsStrings.optional.tr(),
                maxLength: AbsenceRules.maxNote,
                onChanged: cubit.setNote,
              ),
              AppSelect<DoctorEntity?>(
                key: const ValueKey<String>('absence_form_substitute'),
                label: DoctorsStrings.absSubstitute.tr(),
                help: DoctorsStrings.absSubstituteHint.tr(),
                placeholder: DoctorsStrings.absSubstituteNone.tr(),
                items: <DoctorEntity?>[null, ...s.doctors],
                labelOf: (DoctorEntity? x) =>
                    x?.displayName ?? DoctorsStrings.absSubstituteNone.tr(),
                value: _byId(s.doctors, d.defaultSubstituteId),
                onChanged: (DoctorEntity? x) => cubit.setSubstitute(x?.id),
              ),
              for (final AbsenceProblem p in s.problems)
                Text(
                  absenceProblemText(p),
                  key: ValueKey<String>('absence_problem_${p.name}'),
                  style: context.type.caption.copyWith(color: c.danger),
                ),
            ],
          ),
        );
      },
    );
  }

  static DoctorEntity? _byId(List<DoctorEntity> all, String? id) {
    for (final DoctorEntity d in all) {
      if (d.id == id) {
        return d;
      }
    }
    return null;
  }
}

/// The day, or the first and last days, filled with the draft's dates.
class _Dates extends StatefulWidget {
  const _Dates({required this.state, required this.today});

  final AbsenceFormState state;
  final DateTime today;

  @override
  State<_Dates> createState() => _DatesState();
}

class _DatesState extends State<_Dates> {
  late final TextEditingController _from = TextEditingController(
    text: DateInput.format(widget.state.draft.from),
  );
  late final TextEditingController _to = TextEditingController(
    text: DateInput.format(widget.state.draft.to),
  );

  @override
  void didUpdateWidget(_Dates old) {
    super.didUpdateWidget(old);
    // Choosing several days moves the last day one on: show it.
    if (old.state.draft.to != widget.state.draft.to &&
        DateInput.parse(_to.text) != widget.state.draft.to) {
      _to.text = DateInput.format(widget.state.draft.to);
    }
  }

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AbsenceFormCubit cubit = context.read<AbsenceFormCubit>();
    final DateTime today = widget.today;
    final DateTime first = DateTime.utc(today.year, today.month, today.day);
    final DateTime last = DateTime.utc(today.year, today.month, today.day + 365);
    final bool range = widget.state.span == AbsenceSpan.severalDays;
    final AppDateField from = AppDateField(
      key: const ValueKey<String>('absence_form_from'),
      controller: _from,
      label: (range ? DoctorsStrings.absFirstDay : DoctorsStrings.absDay).tr(),
      firstDate: first,
      lastDate: last,
      onDateParsed: cubit.setFrom,
    );
    if (!range) {
      return from;
    }
    return Row(
      spacing: AppSizes.s12,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(child: from),
        Expanded(
          child: AppDateField(
            key: const ValueKey<String>('absence_form_to'),
            controller: _to,
            label: DoctorsStrings.absLastDay.tr(),
            firstDate: first,
            lastDate: last,
            onDateParsed: cubit.setTo,
          ),
        ),
      ],
    );
  }
}

/// Part of a day: the doctor's periods of that day as chips, then from–to.
class _Window extends StatelessWidget {
  const _Window({required this.state});

  final AbsenceFormState state;

  @override
  Widget build(BuildContext context) {
    final AbsenceFormCubit cubit = context.read<AbsenceFormCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        if (state.periods.isNotEmpty) ...<Widget>[
          Text(DoctorsStrings.absPeriods.tr(), style: context.type.subtitle),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              for (final PeriodEntity p in state.periods)
                AppChip(
                  key: ValueKey<String>('absence_form_period_${p.id}'),
                  label: '${clockText(p.startsMin)}–${clockText(p.endsMin)}',
                  selected: state.draft.periodId == p.id,
                  onPressed: () => cubit.pickPeriod(p),
                ),
            ],
          ),
        ],
        Row(
          spacing: AppSizes.s12,
          children: <Widget>[
            Expanded(
              child: AppTimeField(
                key: ValueKey<String>('absence_form_from_min_${state.draft.periodId}'),
                label: DoctorsStrings.absFromTime.tr(),
                value: state.draft.fromMin,
                onChanged: cubit.setFromMin,
              ),
            ),
            Expanded(
              child: AppTimeField(
                key: ValueKey<String>('absence_form_to_min_${state.draft.periodId}'),
                label: DoctorsStrings.absToTime.tr(),
                value: state.draft.toMin,
                onChanged: cubit.setToMin,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
