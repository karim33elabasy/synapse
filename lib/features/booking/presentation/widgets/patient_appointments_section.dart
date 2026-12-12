import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/failure_text.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/billing/presentation/billing_actions.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/presentation/book_sheet.dart';
import 'package:synapse/features/booking/presentation/booking_factory.dart';
import 'package:synapse/features/booking/presentation/manager/book_cubit.dart';
import 'package:synapse/features/booking/presentation/past_visit_sheet.dart';
import 'package:synapse/features/booking/presentation/widgets/appointment_details_sheet.dart';
import 'package:synapse/features/booking/presentation/widgets/request_answer_buttons.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/covered_for_label.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';

String appointmentStatusLabel(AppointmentStatus s) => switch (s) {
  AppointmentStatus.requested => BookingStrings.statusRequested,
  AppointmentStatus.booked => BookingStrings.statusBooked,
  AppointmentStatus.confirmed => BookingStrings.statusConfirmed,
  AppointmentStatus.arrived => BookingStrings.statusArrived,
  AppointmentStatus.inRoom => BookingStrings.statusInRoom,
  AppointmentStatus.done => BookingStrings.statusDone,
  AppointmentStatus.noShow => BookingStrings.statusNoShow,
  AppointmentStatus.cancelled => BookingStrings.statusCancelled,
}.tr();

/// A website request (specs/024) has its own colour: it holds a place but is not a booking yet.
AppTone appointmentStatusTone(AppointmentStatus s) => switch (s) {
  AppointmentStatus.requested => AppTone.primary,
  AppointmentStatus.booked => AppTone.neutral,
  AppointmentStatus.confirmed => AppTone.info,
  AppointmentStatus.arrived || AppointmentStatus.inRoom => AppTone.warning,
  AppointmentStatus.done => AppTone.success,
  AppointmentStatus.noShow || AppointmentStatus.cancelled => AppTone.danger,
};

/// The patient's appointments on the profile, upcoming then past, with a Book button (T034).
/// Shows nothing when the route provides no booking factory.
class PatientAppointmentsSection extends StatelessWidget {
  const PatientAppointmentsSection({required this.patient, super.key});

  final PatientSummaryEntity patient;

  /// «تسجيل زيارة فاتت», then Record visit on the visit just made (services and money, today's cash day).
  Future<void> _pastVisit(BuildContext context, BookingFactory f) async {
    final ({String appointmentId, String doctorId, String branchId})? made =
        await showPastVisitSheet(context, patient: patient, createCubit: f.createPastVisitCubit!);
    if (made == null || !context.mounted) {
      return;
    }
    await openRecordVisit(
      context,
      contactId: patient.id,
      patientName: patient.fullName,
      doctorId: made.doctorId,
      branchId: made.branchId,
      appointmentId: made.appointmentId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final BookingFactory? f = readOptional<BookingFactory>(context);
    if (f == null || f.createPatientAppointmentsCubit == null) {
      return const SizedBox.shrink();
    }
    final ClockService? clock = readOptional<ClockService>(context);
    final DateTime now = clock?.now() ?? DateTime.now().toUtc();
    final String today = DateFormat(
      'yyyy-MM-dd',
    ).format(ClinicTime.at(now, ClinicTime.clinicZone).date);
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
      child: BlocProvider<PatientAppointmentsCubit>(
        create: (_) => f.createPatientAppointmentsCubit!()..watch(patient.id),
        child: AppSection(
          title: BookingStrings.appointmentsTitle.tr(),
          icon: AppIcons.calendar,
          action: f.canBook || f.createPastVisitCubit != null
              ? Wrap(
                  spacing: AppSizes.s8,
                  children: <Widget>[
                    if (f.createPastVisitCubit != null)
                      AppButton(
                        key: const ValueKey<String>('patient_past_visit'),
                        label: BookingStrings.pastAction.tr(),
                        variant: AppButtonVariant.ghost,
                        onPressed: () => unawaited(_pastVisit(context, f)),
                      ),
                    if (f.canBook)
                      AppButton(
                        key: const ValueKey<String>('patient_book'),
                        label: BookingStrings.book.tr(),
                        variant: AppButtonVariant.soft,
                        onPressed: () => openBookSheet(context, patient: patient),
                      ),
                  ],
                )
              : null,
          child: BlocBuilder<PatientAppointmentsCubit, StreamState<List<AppointmentEntity>>>(
            builder: (BuildContext context, StreamState<List<AppointmentEntity>> state) {
              final List<AppointmentEntity> all =
                  state is SuccessStreamState<List<AppointmentEntity>>
                  ? state.data
                  : const <AppointmentEntity>[];
              if (all.isEmpty) {
                return Text(BookingStrings.noAppointments.tr(), style: context.type.caption);
              }
              final List<AppointmentEntity> upcoming =
                  all.where((AppointmentEntity a) => a.date.compareTo(today) >= 0).toList()
                    ..sort((AppointmentEntity a, AppointmentEntity b) {
                      final int d = a.date.compareTo(b.date);
                      return d != 0 ? d : (a.startsMin ?? 0).compareTo(b.startsMin ?? 0);
                    });
              final List<AppointmentEntity> past = all
                  .where((AppointmentEntity a) => a.date.compareTo(today) < 0)
                  .toList();
              return _AppointmentsList(upcoming: upcoming, past: past, row: _row);
            },
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, AppointmentEntity a) {
    final String lang = context.locale.languageCode;
    final String when = <String>[
      '${AppFormat.weekday(DateTime.parse(a.date), lang, short: true)} ${AppFormat.dayMonth(DateTime.parse(a.date), lang)}',
      if (a.startsMin != null) clockText(a.startsMin!),
    ].join(' · ');
    final String who = <String>[?appointmentDoctorText(a), ?a.serviceName].join(' · ');
    final BookingFactory? f = readOptional<BookingFactory>(context);
    final AppointmentStoryCubit Function()? story = f?.createAppointmentStoryCubit;
    return AppListTile(
      key: ValueKey<String>('appointment_${a.id}'),
      // The appointment's whole story (review A item 22).
      onPressed: story == null
          ? null
          : () => unawaited(
              showAppointmentDetailsSheet(
                context,
                appointmentId: a.id,
                createCubit: story,
                canSeeMoney: f!.canSeeMoney,
              ),
            ),
      title: when,
      subtitle: a.status.isRequest && (f?.canBook ?? false)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSizes.s8,
              children: <Widget>[
                Text(who, style: context.type.caption),
                // A website request (specs/024 FR-034a): confirm makes it a booking, decline frees the place.
                RequestAnswerButtons(
                  appointment: a,
                  onAnswer: ({required bool confirm, String? reason}) =>
                      _answer(context, a, confirm: confirm, reason: reason),
                ),
              ],
            )
          : Text(who, style: context.type.caption),
      trailing: AppStatusChip(
        label: appointmentStatusLabel(a.status),
        tone: appointmentStatusTone(a.status),
      ),
    );
  }

  Future<void> _answer(
    BuildContext context,
    AppointmentEntity a, {
    required bool confirm,
    String? reason,
  }) async {
    final Failure? f = await context.read<PatientAppointmentsCubit>().answerRequest(
      a,
      confirm: confirm,
      reason: reason,
    );
    if (!context.mounted) {
      return;
    }
    AppToast.show(
      context,
      message: f == null
          ? (confirm ? BookingStrings.requestConfirmed : BookingStrings.requestDeclined).tr()
          : f.text(context.locale.languageCode),
      tone: f == null ? AppTone.success : AppTone.danger,
    );
  }
}

/// Upcoming, then the past 10 with «عرض المزيد» for 10 more (review A item 22: no longer cut at 10).
class _AppointmentsList extends StatefulWidget {
  const _AppointmentsList({required this.upcoming, required this.past, required this.row});

  final List<AppointmentEntity> upcoming;
  final List<AppointmentEntity> past;
  final Widget Function(BuildContext, AppointmentEntity) row;

  @override
  State<_AppointmentsList> createState() => _AppointmentsListState();
}

class _AppointmentsListState extends State<_AppointmentsList> {
  static const int _step = 10;
  int _shown = _step;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        if (widget.upcoming.isNotEmpty) ...<Widget>[
          Text(BookingStrings.upcoming.tr(), style: context.type.label),
          for (final AppointmentEntity a in widget.upcoming) widget.row(context, a),
        ],
        if (widget.past.isNotEmpty) ...<Widget>[
          Text(BookingStrings.past.tr(), style: context.type.label),
          for (final AppointmentEntity a in widget.past.take(_shown)) widget.row(context, a),
          if (widget.past.length > _shown)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton(
                key: const ValueKey<String>('appointments_more'),
                label: PatientsStrings.timelineMore.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: () => setState(() => _shown += _step),
              ),
            ),
        ],
      ],
    );
  }
}
