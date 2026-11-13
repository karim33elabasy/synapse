import 'dart:async';
import 'dart:ui' as ui;

import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_row.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_tabs.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/app_week_grid.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/booking/domain/rules/free_times.dart';
import 'package:synapse/features/booking/presentation/book_sheet.dart';
import 'package:synapse/features/booking/presentation/booking_factory.dart';
import 'package:synapse/features/booking/presentation/manager/calendar_cubit.dart';
import 'package:synapse/features/booking/presentation/widgets/patient_appointments_section.dart';
import 'package:synapse/features/booking/presentation/widgets/reason_picker.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';

enum CalendarTab { day, week, confirm }

String _time(AppointmentEntity a) =>
    a.startsMin == null ? BookingStrings.walkInNoTime.tr() : clockText(a.startsMin!);

/// The calendar (specs/004 ui-contract "Calendar").
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({this.canManage = true, super.key});

  /// The member may book, change and cancel (`appointments.manage`).
  final bool canManage;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  CalendarTab _tab = CalendarTab.day;

  CalendarCubit get _cubit => context.read<CalendarCubit>();

  @override
  Widget build(BuildContext context) {
    final bool rtl = Directionality.of(context) == ui.TextDirection.rtl;
    return BlocConsumer<CalendarCubit, CalendarState>(
      listenWhen: (CalendarState a, CalendarState b) =>
          (b.failure != null && a.failure != b.failure) || a.done != b.done,
      listener: (BuildContext context, CalendarState s) => s.failure != null
          ? AppToast.show(context, message: s.failure!.messageKey.tr(), tone: AppTone.danger)
          : AppToast.show(context, message: BookingStrings.changed.tr(), tone: AppTone.success),
      builder: (BuildContext context, CalendarState s) {
        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            // Arrows follow the reading direction: in Arabic, left is the next day.
            const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _cubit.moveDay(rtl ? 1 : -1),
            const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                _cubit.moveDay(rtl ? -1 : 1),
            const SingleActivator(LogicalKeyboardKey.keyT): _cubit.goToday,
          },
          child: Focus(
            autofocus: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                AppPageHeader(
                  title: BookingStrings.calendarTitle.tr(),
                  primaryAction: widget.canManage
                      ? AppButton(
                          key: const ValueKey<String>('calendar_book'),
                          label: BookingStrings.book.tr(),
                          icon: AppIcons.add,
                          shortcutHint: 'Ctrl+B',
                          onPressed: () => unawaited(openBookSheet(context)),
                        )
                      : null,
                ),
                AppTabs<CalendarTab>(
                  value: _tab,
                  onChanged: (CalendarTab t) => setState(() => _tab = t),
                  tabs: <AppTab<CalendarTab>>[
                    AppTab<CalendarTab>(value: CalendarTab.day, label: BookingStrings.tabDay.tr()),
                    AppTab<CalendarTab>(
                      value: CalendarTab.week,
                      label: BookingStrings.tabWeek.tr(),
                    ),
                    AppTab<CalendarTab>(
                      value: CalendarTab.confirm,
                      label: BookingStrings.tabConfirm.tr(),
                    ),
                  ],
                ),
                const SizedBox(height: AppSizes.s16),
                if (_tab != CalendarTab.confirm) _dayBar(context, s),
                Expanded(
                  child: !s.loaded
                      ? const AppSkeleton(rows: 4)
                      : switch (_tab) {
                          CalendarTab.day => _dayView(context, s),
                          CalendarTab.week => _weekView(context, s),
                          CalendarTab.confirm => _confirmView(context, s),
                        },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _dayBar(BuildContext context, CalendarState s) {
    final String lang = context.locale.languageCode;
    final DateTime? d = s.day;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
      child: Row(
        spacing: AppSizes.s8,
        children: <Widget>[
          AppIconButton(
            key: const ValueKey<String>('calendar_prev'),
            icon: AppIcons.back(context),
            tooltip: BookingStrings.previous.tr(),
            onPressed: () => _cubit.moveDay(-1),
          ),
          AppButton(
            key: const ValueKey<String>('calendar_today'),
            label: BookingStrings.goToday.tr(),
            variant: AppButtonVariant.secondary,
            shortcutHint: 'T',
            onPressed: _cubit.goToday,
          ),
          AppIconButton(
            key: const ValueKey<String>('calendar_next'),
            icon: AppIcons.next(context),
            tooltip: BookingStrings.next.tr(),
            onPressed: () => _cubit.moveDay(1),
          ),
          if (d != null) Text(DateFormat('EEEE d MMMM', lang).format(d), style: context.type.title),
        ],
      ),
    );
  }

  // Day --------------------------------------------------------------------------------------

  Widget _dayView(BuildContext context, CalendarState s) {
    final List<AppointmentEntity> all = s.calendar.appointments;
    // Every working doctor of the branch, plus any other doctor who still has bookings here
    // (turned off, or no longer at this branch), so no booking is hidden.
    final Set<String> listed = <String>{for (final DoctorEntity d in s.doctors) d.id};
    final Map<String, String> others = <String, String>{
      for (final AppointmentEntity a in all)
        if (!listed.contains(a.doctorId)) a.doctorId: a.doctorName ?? '',
    };
    final List<DoctorEntity> doctors = <DoctorEntity>[
      ...s.doctors,
      for (final MapEntry<String, String> e in others.entries)
        DoctorEntity(
          id: e.key,
          name: e.value,
          departmentId: '',
          offersAllOfSpecialty: false,
          isActive: false,
        ),
    ];
    final List<AppointmentEntity> late = s.lateToClose;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            for (final AppointmentStatus st in AppointmentStatus.values)
              AppStatusChip(label: appointmentStatusLabel(st), tone: appointmentStatusTone(st)),
          ],
        ),
        const SizedBox(height: AppSizes.s12),
        if (widget.canManage && late.isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
            child: AppCard(
              child: Row(
                children: <Widget>[
                  Expanded(child: Text(BookingStrings.late.tr(), style: context.type.bodyStrong)),
                  AppButton(
                    key: const ValueKey<String>('mark_no_shows'),
                    label: BookingStrings.markNoShows.tr(args: <String>['${late.length}']),
                    variant: AppButtonVariant.secondary,
                    onPressed: () => unawaited(_cubit.noShow(late)),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: all.isEmpty
              ? AppEmptyState(icon: AppIcons.calendar, title: BookingStrings.noBookingsDay.tr())
              : ListView(
                  scrollDirection: Axis.horizontal,
                  children: <Widget>[
                    for (final DoctorEntity d in doctors)
                      SizedBox(
                        width: 280,
                        child: Padding(
                          padding: const EdgeInsetsDirectional.only(end: AppSizes.s12),
                          child: _doctorColumn(
                            context,
                            s,
                            d,
                            all.where((AppointmentEntity a) => a.doctorId == d.id).toList()..sort(
                              (AppointmentEntity a, AppointmentEntity b) =>
                                  (a.startsMin ?? 99999).compareTo(b.startsMin ?? 99999),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _doctorColumn(
    BuildContext context,
    CalendarState s,
    DoctorEntity d,
    List<AppointmentEntity> list,
  ) {
    return AppSection(
      title: d.displayName,
      child: list.isEmpty
          ? Text(BookingStrings.noDoctorBookings.tr(), style: context.type.caption)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s8,
              children: <Widget>[for (final AppointmentEntity a in list) _block(context, s, a)],
            ),
    );
  }

  Widget _block(BuildContext context, CalendarState s, AppointmentEntity a) {
    final AppColors c = context.colors;
    final bool clash = s.calendar.clashIds.contains(a.id);
    return AppPressable(
      key: ValueKey<String>('block_${a.id}'),
      onPressed: () => _details(context, a),
      builder: (BuildContext _, PressState _) => Container(
        padding: const EdgeInsets.all(AppSizes.s12),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(AppSizes.r8),
          border: Border.all(color: clash ? c.danger : c.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSizes.s4,
          children: <Widget>[
            Text(_time(a), style: context.type.bodyStrong),
            Text(a.patientName ?? '', style: context.type.body),
            if (a.serviceName != null) Text(a.serviceName!, style: context.type.caption),
            Wrap(
              spacing: AppSizes.s4,
              runSpacing: AppSizes.s4,
              children: <Widget>[
                AppStatusChip(
                  label: appointmentStatusLabel(a.status),
                  tone: appointmentStatusTone(a.status),
                ),
                if (clash) AppStatusChip(label: BookingStrings.clash.tr(), tone: AppTone.danger),
                if (s.isLate(a))
                  AppStatusChip(label: BookingStrings.late.tr(), tone: AppTone.warning),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _details(BuildContext context, AppointmentEntity a) async {
    final CalendarCubit cubit = _cubit;
    final bool waiting =
        a.status == AppointmentStatus.booked || a.status == AppointmentStatus.confirmed;
    await showAppSideSheet<void>(
      context,
      builder: (BuildContext sheet) => AppSideSheet(
        title: BookingStrings.detailsTitle.tr(),
        closeTooltip: CommonStrings.back.tr(),
        onCloseRequested: () => Navigator.of(sheet).pop(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s12,
          children: <Widget>[
            AppInfoRow(label: BookingStrings.fieldPatient.tr(), value: a.patientName ?? ''),
            AppInfoRow(label: BookingStrings.fieldDoctor.tr(), value: a.doctorName ?? ''),
            if (a.serviceName != null)
              AppInfoRow(label: BookingStrings.fieldService.tr(), value: a.serviceName!),
            AppInfoRow(label: BookingStrings.fieldTime.tr(), value: '${a.date} · ${_time(a)}'),
            if ((a.notes ?? '').isNotEmpty)
              AppInfoRow(label: BookingStrings.fieldNotes.tr(), value: a.notes!),
            AppStatusChip(
              label: appointmentStatusLabel(a.status),
              tone: appointmentStatusTone(a.status),
            ),
            if (widget.canManage && waiting)
              Wrap(
                spacing: AppSizes.s8,
                runSpacing: AppSizes.s8,
                children: <Widget>[
                  if (a.date == _dayKey(cubit.state.today))
                    AppButton(
                      key: const ValueKey<String>('details_arrived'),
                      label: BookingStrings.actionArrived.tr(),
                      onPressed: () async {
                        Navigator.of(sheet).pop();
                        await cubit.arrive(a);
                      },
                    ),
                  if (a.startsMin != null)
                    AppButton(
                      key: const ValueKey<String>('details_change_time'),
                      label: BookingStrings.actionChangeTime.tr(),
                      variant: AppButtonVariant.secondary,
                      onPressed: () async {
                        Navigator.of(sheet).pop();
                        await _reschedule(context, cubit, a);
                      },
                    ),
                  AppButton(
                    key: const ValueKey<String>('details_cancel'),
                    label: BookingStrings.actionCancel.tr(),
                    variant: AppButtonVariant.danger,
                    onPressed: () async {
                      final PickedReason? r = await pickReason(
                        sheet,
                        title: BookingStrings.cancelTitle.tr(),
                        reasons: cubit.state.rules.cancelReasons,
                        list: 'cancel',
                      );
                      if (r != null && await cubit.cancel(a, r) && sheet.mounted) {
                        Navigator.of(sheet).pop();
                      }
                    },
                  ),
                  if (cubit.state.isLate(a))
                    AppButton(
                      key: const ValueKey<String>('details_no_show'),
                      label: BookingStrings.actionNoShow.tr(),
                      variant: AppButtonVariant.ghost,
                      onPressed: () async {
                        Navigator.of(sheet).pop();
                        await cubit.noShow(<AppointmentEntity>[a]);
                      },
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  static String _dayKey(DateTime? d) => d == null
      ? ''
      : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _reschedule(BuildContext context, CalendarCubit cubit, AppointmentEntity a) {
    return showAppSideSheet<void>(
      context,
      builder: (BuildContext sheet) =>
          _RescheduleSheet(cubit: cubit, appointment: a, onClose: () => Navigator.of(sheet).pop()),
    );
  }

  // Week -------------------------------------------------------------------------------------

  Widget _weekView(BuildContext context, CalendarState s) {
    final DoctorEntity? doctor = s.doctors
        .where((DoctorEntity d) => d.id == s.weekDoctorId)
        .firstOrNull;
    final DateTime base = s.day ?? s.today ?? DateTime.now();
    final DateTime start = s.weekStartOf(base);
    return ListView(
      children: <Widget>[
        AppSelect<DoctorEntity>(
          key: const ValueKey<String>('week_doctor'),
          label: BookingStrings.weekDoctor.tr(),
          items: s.doctors,
          labelOf: (DoctorEntity d) => d.displayName,
          value: doctor,
          placeholder: BookingStrings.weekDoctor.tr(),
          onChanged: (DoctorEntity d) => _cubit.chooseWeekDoctor(d.id),
        ),
        const SizedBox(height: AppSizes.s12),
        if (doctor != null)
          AppWeekGrid<DoctorEntity>(
            rows: <DoctorEntity>[doctor],
            rowLabel: (DoctorEntity d) => d.displayName,
            weekStart: s.rules.weekStart,
            today: s.today ?? base,
            blocksFor: (DoctorEntity d, int weekday) {
              final DateTime day = DateTime(
                start.year,
                start.month,
                start.day + (weekday - s.rules.weekStart + 7) % 7,
              );
              final String key = _dayKey(day);
              return <Widget>[
                for (final AppointmentEntity a in s.week.where(
                  (AppointmentEntity x) => x.date == key && x.status.isLive,
                ))
                  AppStatusChip(
                    label: '${_time(a)} ${a.patientName ?? ''}',
                    tone: appointmentStatusTone(a.status),
                  ),
              ];
            },
          ),
      ],
    );
  }

  // Confirm tomorrow -------------------------------------------------------------------------

  Widget _confirmView(BuildContext context, CalendarState s) {
    final String lang = context.locale.languageCode;
    final DateTime? day = s.confirm.day;
    if (day == null) {
      return AppEmptyState(icon: AppIcons.phone, title: BookingStrings.confirmNone.tr());
    }
    String stateLabel(ConfirmState c) => switch (c) {
      ConfirmState.none => BookingStrings.confirmStateNone,
      ConfirmState.confirmed => BookingStrings.confirmStateConfirmed,
      ConfirmState.noAnswer => BookingStrings.confirmStateNoAnswer,
    }.tr();
    return ListView(
      children: <Widget>[
        Text(
          BookingStrings.confirmHeading.tr(
            args: <String>[DateFormat('EEEE d MMMM', lang).format(day)],
          ),
          style: context.type.title,
        ),
        const SizedBox(height: AppSizes.s12),
        for (final AppointmentEntity a in s.confirm.appointments)
          AppListTile(
            key: ValueKey<String>('confirm_${a.id}'),
            title: '${_time(a)} · ${a.patientName ?? ''}',
            subtitle: Text(
              <String>[?a.doctorName, ?a.patientPhone, stateLabel(a.confirmState)].join(' · '),
              style: context.type.caption,
            ),
            trailing: widget.canManage
                ? Wrap(
                    spacing: AppSizes.s4,
                    children: <Widget>[
                      AppButton(
                        key: ValueKey<String>('confirm_yes_${a.id}'),
                        label: BookingStrings.confirmYes.tr(),
                        variant: AppButtonVariant.soft,
                        onPressed: () => unawaited(_cubit.confirmCall(a, ConfirmOutcome.confirmed)),
                      ),
                      AppButton(
                        key: ValueKey<String>('confirm_no_answer_${a.id}'),
                        label: BookingStrings.confirmNoAnswer.tr(),
                        variant: AppButtonVariant.ghost,
                        onPressed: () => unawaited(_cubit.confirmCall(a, ConfirmOutcome.noAnswer)),
                      ),
                      AppButton(
                        key: ValueKey<String>('confirm_cancel_${a.id}'),
                        label: BookingStrings.actionCancel.tr(),
                        variant: AppButtonVariant.ghost,
                        onPressed: () async {
                          final PickedReason? r = await pickReason(
                            context,
                            title: BookingStrings.cancelTitle.tr(),
                            reasons: _cubit.state.rules.cancelReasons,
                            list: 'cancel',
                          );
                          if (r != null) {
                            await _cubit.confirmCall(a, ConfirmOutcome.cancelled, r);
                          }
                        },
                      ),
                    ],
                  )
                : null,
          ),
      ],
    );
  }
}

/// "Change time": another day and one of the doctor's free times.
class _RescheduleSheet extends StatefulWidget {
  const _RescheduleSheet({required this.cubit, required this.appointment, required this.onClose});

  final CalendarCubit cubit;
  final AppointmentEntity appointment;
  final VoidCallback onClose;

  @override
  State<_RescheduleSheet> createState() => _RescheduleSheetState();
}

class _RescheduleSheetState extends State<_RescheduleSheet> {
  late DateTime _day;
  FreeTime? _time;
  StreamSubscription<Either<Failure, List<FreeTime>>>? _sub;
  List<FreeTime> _free = const <FreeTime>[];

  @override
  void initState() {
    super.initState();
    _day = DateTime.parse(widget.appointment.date);
    _watch();
  }

  void _watch() {
    unawaited(_sub?.cancel());
    _sub = widget.cubit.freeTimes(widget.appointment, _day).listen((
      Either<Failure, List<FreeTime>> r,
    ) {
      if (mounted) {
        setState(() => _free = r.getOrElse(() => const <FreeTime>[]));
      }
    });
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DateTime today = widget.cubit.state.today ?? _day;
    return AppSideSheet(
      title: BookingStrings.rescheduleTitle.tr(),
      closeTooltip: CommonStrings.back.tr(),
      onCloseRequested: widget.onClose,
      footer: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: AppButton(
          key: const ValueKey<String>('reschedule_save'),
          label: BookingStrings.rescheduleSave.tr(),
          onPressed: _time == null
              ? null
              : () async {
                  if (await widget.cubit.reschedule(widget.appointment, _day, _time!.startsMin)) {
                    widget.onClose();
                  }
                },
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Text(widget.appointment.patientName ?? '', style: context.type.subtitle),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              for (int i = 0; i < 14; i++)
                Builder(
                  builder: (BuildContext _) {
                    final DateTime d = DateTime(today.year, today.month, today.day + i);
                    return AppChip(
                      label: i == 0
                          ? BookingStrings.today.tr()
                          : '${TimeStrings.weekday(d.weekday).tr()} ${d.day}',
                      selected: d == _day,
                      onPressed: () {
                        setState(() {
                          _day = d;
                          _time = null;
                        });
                        _watch();
                      },
                    );
                  },
                ),
            ],
          ),
          if (_free.isEmpty)
            AppStatusChip(label: BookingStrings.noFreeTimes.tr())
          else
            Wrap(
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s8,
              children: <Widget>[
                for (final FreeTime t in _free)
                  AppChip(
                    key: ValueKey<String>('reschedule_time_${t.startsMin}'),
                    label: clockText(t.startsMin),
                    selected: _time == t,
                    onPressed: () => setState(() => _time = t),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
