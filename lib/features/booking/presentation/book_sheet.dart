import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/time_input.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_date_field.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/rules/free_times.dart';
import 'package:synapse/features/booking/presentation/manager/book_cubit.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';

/// Opens the Book sheet (specs/004 ui-contract "Book"). [patient] is preselected when given.
Future<void> showBookSheet(
  BuildContext context, {
  required BookCubit Function() createCubit,
  PatientSummaryEntity? patient,
  Future<PatientSummaryEntity?> Function(BuildContext context)? onNewPatient,
}) {
  return showAppSideSheet<void>(
    context,
    builder: (BuildContext sheet) => BlocProvider<BookCubit>(
      create: (_) => createCubit()..start(patient: patient),
      child: BookSheet(onClose: () => Navigator.of(sheet).pop(), onNewPatient: onNewPatient),
    ),
  );
}

/// Time of day text in the clinic's clock.
String clockText(int minutes) =>
    TimeInput.clock(minutes, amLabel: TimeStrings.am.tr(), pmLabel: TimeStrings.pm.tr());

String _codeAndPhone(PatientSummaryEntity p) => '${p.code} · ${p.phone}';

String _dayText(DateTime d, String lang) => DateFormat('EEEE d MMMM', lang).format(d);

class BookSheet extends StatefulWidget {
  const BookSheet({required this.onClose, this.onNewPatient, super.key});

  final VoidCallback onClose;
  final Future<PatientSummaryEntity?> Function(BuildContext context)? onNewPatient;

  @override
  State<BookSheet> createState() => _BookSheetState();
}

class _BookSheetState extends State<BookSheet> {
  final TextEditingController _search = TextEditingController();
  final TextEditingController _notes = TextEditingController();
  final TextEditingController _otherDay = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    _notes.dispose();
    _otherDay.dispose();
    super.dispose();
  }

  String _missingLabel(BookMissing m) => switch (m) {
    BookMissing.patient => BookingStrings.fieldPatient,
    BookMissing.service => BookingStrings.fieldService,
    BookMissing.doctor => BookingStrings.fieldDoctor,
    BookMissing.time => BookingStrings.fieldTime,
  }.tr();

  void _save(BookCubit cubit, {bool confirmed = false}) =>
      unawaited(cubit.save(notes: _notes.text, sameDayConfirmed: confirmed));

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    return BlocConsumer<BookCubit, BookState>(
      listenWhen: (BookState a, BookState b) =>
          a.savedId != b.savedId || (!a.sameDayAsked && b.sameDayAsked),
      listener: (BuildContext context, BookState state) async {
        final BookCubit cubit = context.read<BookCubit>();
        if (state.savedId != null) {
          widget.onClose();
          AppToast.show(
            context,
            tone: AppTone.success,
            message: BookingStrings.saved.tr(
              args: <String>[
                state.patient?.fullName ?? '',
                _dayText(state.day!, lang),
                clockText(state.time!.startsMin),
                state.doctor?.displayName ?? '',
              ],
            ),
          );
          return;
        }
        if (state.sameDayAsked) {
          final bool yes = await showAppConfirm(
            context,
            title: BookingStrings.sameDayTitle.tr(),
            body: BookingStrings.sameDay.tr(),
            confirmLabel: BookingStrings.sameDayContinue.tr(),
            cancelLabel: CommonStrings.back.tr(),
          );
          if (yes) {
            _save(cubit, confirmed: true);
          }
        }
      },
      builder: (BuildContext context, BookState state) {
        final BookCubit cubit = context.read<BookCubit>();
        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.enter, control: true): () => _save(cubit),
          },
          child: AppSideSheet(
            title: BookingStrings.bookTitle.tr(),
            closeTooltip: CommonStrings.back.tr(),
            onCloseRequested: widget.onClose,
            footer: Row(
              spacing: AppSizes.s12,
              children: <Widget>[
                if (state.missing != null)
                  Expanded(
                    child: AppStatusChip(
                      label: BookingStrings.missing.tr(
                        args: <String>[_missingLabel(state.missing!)],
                      ),
                      tone: AppTone.warning,
                    ),
                  )
                else
                  const Spacer(),
                AppButton(
                  key: const ValueKey<String>('book_save'),
                  label: BookingStrings.save.tr(),
                  isLoading: state.busy,
                  shortcutHint: 'Ctrl+Enter',
                  onPressed: state.busy ? null : () => _save(cubit),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s16,
              children: <Widget>[
                if (state.failure != null)
                  AppStatusChip(label: state.failure!.messageKey.tr(), tone: AppTone.danger),
                _patientField(context, cubit, state),
                AppSelect<ServiceEntity>(
                  key: const ValueKey<String>('book_service'),
                  label: BookingStrings.fieldService.tr(),
                  items: state.services,
                  labelOf: (ServiceEntity s) =>
                      '${s.displayName(lang)} · ${BookingStrings.serviceMinutes.tr(args: <String>['${s.durationMin}'])}',
                  value: state.service,
                  placeholder: BookingStrings.fieldService.tr(),
                  onChanged: cubit.chooseService,
                ),
                if (state.branches.length > 1)
                  AppSelect<DoctorBranchEntity>(
                    key: const ValueKey<String>('book_branch'),
                    label: BookingStrings.fieldBranch.tr(),
                    items: state.branches,
                    labelOf: (DoctorBranchEntity b) => b.name,
                    value: state.branches
                        .where((DoctorBranchEntity b) => b.id == state.branchId)
                        .firstOrNull,
                    placeholder: BookingStrings.fieldBranch.tr(),
                    onChanged: (DoctorBranchEntity b) => cubit.chooseBranch(b.id),
                  ),
                _doctorField(cubit, state),
                _dayField(context, cubit, state, lang),
                _timeField(cubit, state),
                AppSegmented<AppointmentKind>(
                  key: const ValueKey<String>('book_kind'),
                  label: BookingStrings.fieldKind.tr(),
                  value: state.kind,
                  onChanged: cubit.chooseKind,
                  segments: <AppSegment<AppointmentKind>>[
                    AppSegment<AppointmentKind>(
                      value: AppointmentKind.newVisit,
                      label: BookingStrings.kindNew.tr(),
                    ),
                    AppSegment<AppointmentKind>(
                      value: AppointmentKind.followUp,
                      label: BookingStrings.kindFollowUp.tr(),
                    ),
                  ],
                ),
                AppSegmented<AppointmentSource>(
                  key: const ValueKey<String>('book_source'),
                  label: BookingStrings.fieldSource.tr(),
                  value: state.source,
                  onChanged: cubit.chooseSource,
                  segments: <AppSegment<AppointmentSource>>[
                    AppSegment<AppointmentSource>(
                      value: AppointmentSource.desk,
                      label: BookingStrings.sourceDesk.tr(),
                    ),
                    AppSegment<AppointmentSource>(
                      value: AppointmentSource.phone,
                      label: BookingStrings.sourcePhone.tr(),
                    ),
                  ],
                ),
                AppTextField(
                  key: const ValueKey<String>('book_notes'),
                  controller: _notes,
                  label: BookingStrings.fieldNotes.tr(),
                  maxLength: 500,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _patientField(BuildContext context, BookCubit cubit, BookState state) {
    final PatientSummaryEntity? p = state.patient;
    if (p != null) {
      return AppListTile(
        key: const ValueKey<String>('book_patient_chosen'),
        title: p.fullName,
        subtitle: Text(_codeAndPhone(p), style: context.type.caption),
        trailing: AppButton(
          label: BookingStrings.changePatient.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () {
            cubit.choosePatient(null);
            _search.clear();
          },
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        AppTextField(
          key: const ValueKey<String>('book_patient_search'),
          controller: _search,
          label: BookingStrings.fieldPatient.tr(),
          placeholder: BookingStrings.searchPatient.tr(),
          autofocus: true,
          onChanged: cubit.searchPatients,
        ),
        for (final PatientSummaryEntity r in state.patientResults)
          AppListTile(
            key: ValueKey<String>('book_patient_${r.id}'),
            title: r.fullName,
            subtitle: Text(_codeAndPhone(r), style: context.type.caption),
            onPressed: () => cubit.choosePatient(r),
          ),
        if (widget.onNewPatient != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              key: const ValueKey<String>('book_new_patient'),
              label: BookingStrings.newPatient.tr(),
              variant: AppButtonVariant.soft,
              onPressed: () async {
                final PatientSummaryEntity? created = await widget.onNewPatient!(context);
                if (created != null) {
                  cubit.choosePatient(created);
                }
              },
            ),
          ),
      ],
    );
  }

  Widget _doctorField(BookCubit cubit, BookState state) {
    final List<DoctorEntity> doctors = state.doctorsForService;
    if (state.service != null && doctors.isEmpty) {
      return AppStatusChip(label: BookingStrings.noDoctorForService.tr(), tone: AppTone.warning);
    }
    return AppSelect<DoctorEntity>(
      key: const ValueKey<String>('book_doctor'),
      label: BookingStrings.fieldDoctor.tr(),
      items: doctors,
      labelOf: (DoctorEntity d) => d.displayName,
      value: state.doctor,
      placeholder: BookingStrings.fieldDoctor.tr(),
      onChanged: cubit.chooseDoctor,
    );
  }

  Widget _dayField(BuildContext context, BookCubit cubit, BookState state, String lang) {
    final DateTime? today = state.today;
    if (today == null) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        Text(BookingStrings.fieldDay.tr(), style: context.type.label),
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            for (int i = 0; i < 14; i++)
              Builder(
                builder: (BuildContext _) {
                  final DateTime d = DateTime(today.year, today.month, today.day + i);
                  return AppChip(
                    key: ValueKey<String>('book_day_$i'),
                    label: i == 0
                        ? BookingStrings.today.tr()
                        : '${TimeStrings.weekday(d.weekday).tr()} ${d.day}',
                    selected: state.day == d,
                    onPressed: () => cubit.chooseDay(d),
                  );
                },
              ),
          ],
        ),
        AppDateField(
          key: const ValueKey<String>('book_other_day'),
          controller: _otherDay,
          label: BookingStrings.otherDay.tr(),
          onDateParsed: (DateTime? d) {
            if (d != null && !d.isBefore(today)) {
              cubit.chooseDay(d);
            }
          },
        ),
        if (state.day != null) Text(_dayText(state.day!, lang), style: context.type.caption),
      ],
    );
  }

  Widget _timeField(BookCubit cubit, BookState state) {
    if (state.doctor == null || state.day == null) {
      return const SizedBox.shrink();
    }
    if (state.freeTimes.isEmpty) {
      return AppStatusChip(label: BookingStrings.noFreeTimes.tr());
    }
    final Map<PartOfDay, List<FreeTime>> groups = <PartOfDay, List<FreeTime>>{};
    for (final FreeTime t in state.freeTimes) {
      groups.putIfAbsent(t.part, () => <FreeTime>[]).add(t);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        Text(BookingStrings.fieldTime.tr(), style: context.type.label),
        for (final MapEntry<PartOfDay, List<FreeTime>> g in groups.entries) ...<Widget>[
          Text(
            switch (g.key) {
              PartOfDay.morning => BookingStrings.partMorning,
              PartOfDay.afternoon => BookingStrings.partAfternoon,
              PartOfDay.evening => BookingStrings.partEvening,
            }.tr(),
            style: context.type.caption,
          ),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              for (final FreeTime t in g.value)
                AppChip(
                  key: ValueKey<String>('book_time_${t.startsMin}'),
                  label: t.overLimit
                      ? '${clockText(t.startsMin)} · ${BookingStrings.overLimit.tr()}'
                      : clockText(t.startsMin),
                  selected: state.time == t,
                  onPressed: () => cubit.chooseTime(t),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
