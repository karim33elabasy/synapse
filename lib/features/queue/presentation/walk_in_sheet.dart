import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/failure_text.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/queue_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/presentation/book_sheet.dart';
import 'package:synapse/features/booking/presentation/booking_factory.dart';
import 'package:synapse/features/booking/presentation/widgets/booking_rules_card.dart';
import 'package:synapse/features/booking/presentation/widgets/doctor_picker_field.dart';
import 'package:synapse/features/booking/presentation/widgets/visit_advice_card.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/rules/queue_rules.dart';
import 'package:synapse/features/queue/presentation/manager/walk_in_cubit.dart';

/// Opens the walk-in sheet; returns the new ticket when one was added. [doctorId] and [patient]
/// prefill it.
Future<TicketEntity?> showWalkInSheet(
  BuildContext context, {
  required WalkInCubit Function() createCubit,
  String? doctorId,
  PatientSummaryEntity? patient,
  Future<PatientSummaryEntity?> Function(BuildContext context, {String? query})? onNewPatient,
}) {
  // A doctor who takes no walk-ins is booked instead: the Book sheet opens from this route.
  final BookingFactory? booking = readOptional<BookingFactory>(context);
  final void Function(String doctorId, PatientSummaryEntity? patient)? bookInstead =
      booking == null || !booking.canBook
      ? null
      : (String doctorId, PatientSummaryEntity? p) {
          if (context.mounted) {
            // The patient is standing at the desk: the booking comes from the desk.
            unawaited(
              openBookSheet(
                context,
                doctorId: doctorId,
                patient: p,
                source: AppointmentSource.desk,
              ),
            );
          }
        };
  return showAppSideSheet<TicketEntity>(
    context,
    builder: (BuildContext sheet) => BlocProvider<WalkInCubit>(
      create: (_) => createCubit()..start(doctorId: doctorId, patient: patient),
      child: _WalkInSheet(
        onClose: (TicketEntity? t) => Navigator.of(sheet).pop(t),
        onNewPatient: onNewPatient,
        onBookInstead: bookInstead,
      ),
    ),
  );
}

String _codeAndPhone(PatientSummaryEntity p) => '${p.code} · ${p.phone}';

class _WalkInSheet extends StatefulWidget {
  const _WalkInSheet({required this.onClose, this.onNewPatient, this.onBookInstead});

  final void Function(TicketEntity? t) onClose;

  /// Opens the Book sheet for the doctor and patient; null when this route cannot book.
  final void Function(String doctorId, PatientSummaryEntity? patient)? onBookInstead;
  final Future<PatientSummaryEntity?> Function(BuildContext context, {String? query})? onNewPatient;

  @override
  State<_WalkInSheet> createState() => _WalkInSheetState();
}

class _WalkInSheetState extends State<_WalkInSheet> {
  final TextEditingController _search = TextEditingController();
  final TextEditingController _offDayReason = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    _offDayReason.dispose();
    super.dispose();
  }

  /// The doctor's booking rules, as in the Book sheet (where each one comes from).
  Widget _rules(BuildContext context, WalkInState state) {
    final DoctorEntity d = state.doctor!;
    final String lang = context.locale.languageCode;
    return BookingRulesCard(
      key: ValueKey<String>('walk_in_rules_${d.id}'),
      doctorName: d.displayName,
      settings: state.settings,
      departmentName: state.departments
          .where((DepartmentEntity x) => x.id == d.departmentId)
          .firstOrNull
          ?.displayName(lang),
      branchName: state.branchName,
      keyPrefix: 'walk_in',
    );
  }

  /// A doctor who sees booked patients only: say so and offer the booking instead.
  Widget _noWalkIns(BuildContext context, WalkInState state) {
    final DoctorEntity d = state.doctor!;
    final void Function(String doctorId, PatientSummaryEntity? patient)? book =
        widget.onBookInstead;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        AppStatusChip(
          key: const ValueKey<String>('walk_in_no_walk_ins'),
          label: QueueStrings.walkInNoWalkIns.tr(args: <String>[d.displayName]),
          tone: AppTone.warning,
        ),
        if (book != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              key: const ValueKey<String>('walk_in_book_instead'),
              label: QueueStrings.walkInBookInstead.tr(),
              variant: AppButtonVariant.secondary,
              onPressed: () {
                widget.onClose(null);
                book(d.id, state.patient);
              },
            ),
          ),
      ],
    );
  }

  String _busyText(DoctorBusy b) => QueueStrings.busyLine.tr(
    args: <String>[
      '${b.waiting}',
      b.nextFreeMin == null ? QueueStrings.busyNoFree.tr() : clockText(b.nextFreeMin!),
      '${b.stillBooked}',
    ],
  );

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<WalkInCubit, WalkInState>(
      listenWhen: (WalkInState a, WalkInState b) => a.added != b.added && b.added != null,
      listener: (BuildContext context, WalkInState state) => widget.onClose(state.added),
      builder: (BuildContext context, WalkInState state) {
        final WalkInCubit cubit = context.read<WalkInCubit>();
        // A doctor who takes no walk-ins is booked instead; otherwise Add says what is missing.
        final bool noWalkIns =
            (state.policyReady && !state.takesWalkIns) ||
            state.failure is WalkInBookingsOnlyFailure;
        // A doctor off today: only a manager adds, with a reason, and the sheet says so before Add is pressed.
        final bool offDay = state.doctorOffToday || state.failure is WalkInOffDayFailure;
        final bool blockedOff = offDay && !cubit.canAddOffDay;
        final bool ready = !state.busy && !noWalkIns;
        return AppSideSheet(
          title: QueueStrings.walkIn.tr(),
          closeTooltip: CommonStrings.back.tr(),
          onCloseRequested: () => widget.onClose(null),
          footer: Row(
            spacing: AppSizes.s12,
            children: <Widget>[
              if (state.missing != null)
                Expanded(
                  child: AppStatusChip(
                    key: const ValueKey<String>('walk_in_missing'),
                    label: switch (state.missing!) {
                      WalkInMissing.patient => BookingStrings.needPatient,
                      WalkInMissing.specialty => BookingStrings.needSpecialty,
                      WalkInMissing.doctor => BookingStrings.needDoctor,
                    }.tr(),
                    tone: AppTone.warning,
                    icon: AppIcons.warning,
                  ),
                )
              else
                const Spacer(),
              if (offDay && cubit.canAddOffDay)
                ListenableBuilder(
                  listenable: _offDayReason,
                  builder: (BuildContext context, Widget? _) => AppButton(
                    key: const ValueKey<String>('walk_in_off_day_add'),
                    label: QueueStrings.walkInOffDayAdd.tr(),
                    variant: AppButtonVariant.secondary,
                    disabledReason: QueueStrings.walkInOffDayReasonNeeded.tr(),
                    onPressed: ready && _offDayReason.text.trim().length >= 3
                        ? () => unawaited(cubit.add(offDayReason: _offDayReason.text.trim()))
                        : null,
                  ),
                ),
              if ((state.full && state.settings.allowOver) || state.late)
                AppButton(
                  key: const ValueKey<String>('walk_in_anyway'),
                  label: QueueStrings.walkInAddAnyway.tr(),
                  variant: AppButtonVariant.secondary,
                  onPressed: ready
                      ? () => unawaited(cubit.add(anyway: state.full, late: state.late))
                      : null,
                ),
              AppButton(
                key: const ValueKey<String>('walk_in_add'),
                label: QueueStrings.walkInAdd.tr(),
                isLoading: state.busy,
                disabledReason: noWalkIns
                    ? QueueStrings.noWalkInsReason.tr()
                    : blockedOff
                    ? QueueStrings.walkInOffDayAsk.tr()
                    : null,
                onPressed: ready && !offDay ? () => unawaited(cubit.add()) : null,
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s16,
            children: <Widget>[
              if (state.failure != null)
                AppStatusChip(
                  label: state.failure!.text(context.locale.languageCode),
                  tone: AppTone.danger,
                ),
              if (offDay && state.doctor != null)
                AppStatusChip(
                  key: const ValueKey<String>('walk_in_off_day_notice'),
                  label: QueueStrings.walkInDoctorOff.tr(args: <String>[state.doctor!.name]),
                  tone: AppTone.warning,
                  icon: AppIcons.warning,
                ),
              if (offDay)
                cubit.canAddOffDay
                    ? AppTextField(
                        key: const ValueKey<String>('walk_in_off_day_reason'),
                        controller: _offDayReason,
                        autofocus: true,
                        label: QueueStrings.walkInOffDayReason.tr(),
                        help: QueueStrings.walkInOffDayReasonHelp.tr(),
                      )
                    : AppStatusChip(
                        key: const ValueKey<String>('walk_in_off_day_ask'),
                        label: QueueStrings.walkInOffDayAsk.tr(),
                        tone: AppTone.warning,
                      ),
              if (state.patient != null)
                AppListTile(
                  key: const ValueKey<String>('walk_in_patient_chosen'),
                  title: state.patient!.fullName,
                  subtitle: Text(_codeAndPhone(state.patient!), style: context.type.caption),
                  trailing: AppButton(
                    label: BookingStrings.changePatient.tr(),
                    variant: AppButtonVariant.ghost,
                    onPressed: () {
                      cubit.choosePatient(null);
                      _search.clear();
                    },
                  ),
                )
              else ...<Widget>[
                AppTextField(
                  key: const ValueKey<String>('walk_in_search'),
                  controller: _search,
                  label: BookingStrings.fieldPatient.tr(),
                  placeholder: BookingStrings.searchPatient.tr(),
                  help: BookingStrings.patientSearchHelp.tr(),
                  autofocus: true,
                  onChanged: cubit.search,
                ),
                for (final PatientSummaryEntity r in state.results)
                  AppListTile(
                    key: ValueKey<String>('walk_in_patient_${r.id}'),
                    title: r.fullName,
                    subtitle: Text(_codeAndPhone(r), style: context.type.caption),
                    onPressed: () => cubit.choosePatient(r),
                  ),
                if (widget.onNewPatient != null)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppButton(
                      key: const ValueKey<String>('walk_in_new_patient'),
                      label: BookingStrings.newPatient.tr(),
                      variant: AppButtonVariant.soft,
                      onPressed: () async {
                        // The search text prefills the new patient (review A item 1).
                        final PatientSummaryEntity? p = await widget.onNewPatient!(
                          context,
                          query: _search.text,
                        );
                        if (p != null) {
                          cubit.choosePatient(p);
                        }
                      },
                    ),
                  ),
              ],
              DoctorPickerField(
                keyPrefix: 'walk_in',
                picker: state.picker,
                selected: state.doctor,
                byApp: state.doctorByApp,
                onSpecialty: cubit.chooseDepartment,
                onTodayOnly: cubit.chooseTodayOnly,
                onSearch: cubit.searchDoctors,
                onDoctor: cubit.chooseDoctor,
              ),
              if (state.policyReady) _rules(context, state),
              if (noWalkIns) _noWalkIns(context, state),
              if (state.busyLine != null && !noWalkIns)
                AppStatusChip(label: _busyText(state.busyLine!), tone: AppTone.info),
              if (state.advice != null && state.doctor != null) ...<Widget>[
                AppSegmented<bool>(
                  key: const ValueKey<String>('walk_in_kind'),
                  label: BookingStrings.fieldKind.tr(),
                  value: state.followUp,
                  onChanged: cubit.setFollowUp,
                  segments: <AppSegment<bool>>[
                    AppSegment<bool>(value: false, label: BookingStrings.kindNew.tr()),
                    AppSegment<bool>(value: true, label: BookingStrings.kindFollowUp.tr()),
                  ],
                ),
                VisitAdviceCard(
                  advice: state.advice!,
                  doctorName: state.doctor!.displayName,
                  today: cubit.today,
                  chosen: state.followUp ? AppointmentKind.followUp : AppointmentKind.newVisit,
                  keyPrefix: 'walk_in',
                ),
              ],
              // A patient standing here who wants another day (review A item 16).
              if (!noWalkIns && state.doctor != null && widget.onBookInstead != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppButton(
                    key: const ValueKey<String>('walk_in_book_later'),
                    label: QueueStrings.walkInBookLater.tr(),
                    variant: AppButtonVariant.ghost,
                    icon: AppIcons.calendar,
                    onPressed: () {
                      final DoctorEntity d = state.doctor!;
                      widget.onClose(null);
                      widget.onBookInstead!(d.id, state.patient);
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
