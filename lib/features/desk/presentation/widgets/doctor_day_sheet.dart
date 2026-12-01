import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/presentation/widgets/website_mark.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/desk/domain/doctor_day.dart';
import 'package:synapse/features/desk/presentation/manager/desk_cubit.dart';
import 'package:synapse/features/desk/presentation/widgets/desk_block.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/presentation/widgets/ticket_status.dart';

/// "Dr X today": everyone the doctor has today, in order, with the row's action. It answers
/// "who does Dr X have today?" without leaving the Desk, and stays live while it is open.
Future<void> showDoctorDay(
  BuildContext context, {
  required DeskCubit cubit,
  required String doctorId,
  required ValueChanged<AppointmentEntity> onArrived,
}) {
  return showAppSideSheet<void>(
    context,
    builder: (BuildContext sheet) => BlocProvider<DeskCubit>.value(
      value: cubit,
      child: DoctorDaySheet(
        doctorId: doctorId,
        onArrived: onArrived,
        onClose: () => Navigator.of(sheet).pop(),
      ),
    ),
  );
}

class DoctorDaySheet extends StatelessWidget {
  const DoctorDaySheet({
    required this.doctorId,
    required this.onArrived,
    required this.onClose,
    super.key,
  });

  final String doctorId;
  final ValueChanged<AppointmentEntity> onArrived;
  final VoidCallback onClose;

  /// A ticket's stage reads with the same word and colour as on the Queue tab.
  (String, AppTone) _chip(DayRow r) => switch (r.stage) {
    DayStage.inRoom => ticketStatusLook(TicketStatus.inRoom),
    DayStage.called => ticketStatusLook(TicketStatus.called),
    DayStage.waiting => ticketStatusLook(TicketStatus.waiting),
    DayStage.booked =>
      r.late
          ? (DeskStrings.deskLateChip, AppTone.warning)
          : (DeskStrings.deskStBooked, AppTone.neutral),
    DayStage.done => ticketStatusLook(TicketStatus.done),
    DayStage.left => ticketStatusLook(TicketStatus.left),
    DayStage.noShow => (DeskStrings.deskStNoShow, AppTone.danger),
  };

  String _lead(DayRow r) {
    final int? starts = r.appointment?.startsMin ?? r.ticket?.bookedStartsMin;
    if ((r.stage == DayStage.waiting || r.stage == DayStage.called) && r.turn != null) {
      return DeskStrings.deskTurn.tr(args: <String>['${r.turn}']);
    }
    if (starts != null) {
      return deskClock(starts);
    }
    final int? no = r.appointment?.bookingNo ?? r.ticket?.bookingNo;
    return no == null ? '' : '#$no';
  }

  String? _sub(DayRow r, DateTime now) {
    if ((r.stage == DayStage.waiting || r.stage == DayStage.called) &&
        r.ticket?.arrivedAt != null) {
      final int m = now.difference(r.ticket!.arrivedAt!).inMinutes;
      return m <= 0 ? null : DeskStrings.deskWaitedMin.tr(args: <String>['$m']);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DeskCubit, DeskState>(
      builder: (BuildContext context, DeskState state) {
        final AppColors c = context.colors;
        final DeskCubit cubit = context.read<DeskCubit>();
        final DeskSnapshot? s = state.snapshot;
        String name = '';
        for (final DoctorLite d in s?.doctors ?? const <DoctorLite>[]) {
          if (d.id == doctorId) {
            name = d.name;
          }
        }
        final List<DayRow> rows = s == null
            ? const <DayRow>[]
            : doctorDay(s, doctorId, rule: state.settingsOf(doctorId).queueRule);
        final bool someoneIn = s?.inRoomOf(doctorId) != null;
        return AppSideSheet(
          key: const ValueKey<String>('doctor_day_sheet'),
          title: DeskStrings.deskDoctorToday.tr(args: <String>[name]),
          closeTooltip: DeskStrings.deskClose.tr(),
          onCloseRequested: onClose,
          footer: Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              Expanded(
                child: AppButton(
                  key: const ValueKey<String>('day_next_in'),
                  label: DeskStrings.deskCallNext.tr(),
                  size: AppButtonSize.lg,
                  expand: true,
                  onPressed: () => cubit.nextIn(doctorId),
                ),
              ),
              AppButton(
                key: const ValueKey<String>('day_out'),
                label: DeskStrings.deskOut.tr(),
                variant: AppButtonVariant.secondary,
                size: AppButtonSize.lg,
                onPressed: someoneIn ? () => cubit.out(doctorId) : null,
              ),
            ],
          ),
          child: rows.isEmpty
              ? Text(
                  DeskStrings.deskDayEmpty.tr(),
                  key: const ValueKey<String>('doctor_day_empty'),
                  style: context.type.body.copyWith(color: c.textSecondary),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (int i = 0; i < rows.length; i++) ...<Widget>[
                      if (i > 0) Container(height: 1, color: c.border),
                      _row(context, rows[i], s!.now),
                    ],
                  ],
                ),
        );
      },
    );
  }

  Widget _row(BuildContext context, DayRow r, DateTime now) {
    final AppColors c = context.colors;
    final (String, AppTone) chip = _chip(r);
    final AppointmentEntity? a = r.appointment;
    return DeskRow(
      key: ValueKey<String>('day_row_${r.id}'),
      leading: SizedBox(
        width: AppSizes.s64,
        child: Text(
          _lead(r),
          style: context.type.numeric(context.type.bodyStrong).copyWith(color: c.textSecondary),
        ),
      ),
      title: r.name,
      subtitle: <String>[?_sub(r, now), ?(a == null ? null : websiteMark(a))].join(' · '),
      trailing: Wrap(
        spacing: AppSizes.s8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          AppStatusChip(label: chip.$1.tr(), tone: chip.$2),
          if (r.stage == DayStage.booked && a != null)
            AppButton(
              key: ValueKey<String>('day_arrived_${a.id}'),
              label: DeskStrings.deskArrived.tr(),
              variant: AppButtonVariant.soft,
              size: AppButtonSize.lg,
              onPressed: () => onArrived(a),
            ),
        ],
      ),
    );
  }
}
