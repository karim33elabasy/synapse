import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/rules/free_times.dart';
import 'package:synapse/features/desk/presentation/manager/desk_cubit.dart';
import 'package:synapse/features/desk/presentation/widgets/desk_block.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/covered_for_label.dart';

/// "Change time" from the phone call: another day and one of the doctor's free times.
/// Returns true when the booking was moved.
Future<bool> showChangeTime(
  BuildContext context, {
  required DeskCubit cubit,
  required AppointmentEntity appointment,
}) async {
  final bool? moved = await showAppSideSheet<bool>(
    context,
    builder: (BuildContext sheet) => _ChangeTimeSheet(
      cubit: cubit,
      appointment: appointment,
      onClose: (bool moved) => Navigator.of(sheet).pop(moved),
    ),
  );
  return moved ?? false;
}

class _ChangeTimeSheet extends StatefulWidget {
  const _ChangeTimeSheet({required this.cubit, required this.appointment, required this.onClose});

  final DeskCubit cubit;
  final AppointmentEntity appointment;
  final ValueChanged<bool> onClose;

  @override
  State<_ChangeTimeSheet> createState() => _ChangeTimeSheetState();
}

class _ChangeTimeSheetState extends State<_ChangeTimeSheet> {
  late final DateTime _today = ClinicTime.at(widget.cubit.clock.now(), ClinicTime.clinicZone).date;
  late DateTime _day;
  FreeTime? _time;
  bool _saving = false;
  StreamSubscription<List<FreeTime>>? _sub;
  List<FreeTime> _free = const <FreeTime>[];

  @override
  void initState() {
    super.initState();
    final DateTime booked = DateTime.parse(widget.appointment.date);
    _day = booked.isBefore(_today) ? _today : booked;
    _watch();
  }

  void _watch() {
    unawaited(_sub?.cancel());
    _sub = widget.cubit.freeTimes(widget.appointment, _day).listen((List<FreeTime> l) {
      if (mounted) {
        setState(() => _free = l);
      }
    });
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final bool ok = await widget.cubit.reschedule(widget.appointment, _day, _time!.startsMin);
    if (!mounted) {
      return;
    }
    setState(() => _saving = false);
    if (ok) {
      widget.onClose(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AppSideSheet(
      key: const ValueKey<String>('change_time_sheet'),
      title: DeskStrings.deskCallChange.tr(),
      closeTooltip: DeskStrings.deskClose.tr(),
      onCloseRequested: () => widget.onClose(false),
      footer: AppButton(
        key: const ValueKey<String>('change_time_save'),
        label: DeskStrings.deskChangeSave.tr(),
        size: AppButtonSize.lg,
        expand: true,
        isLoading: _saving,
        disabledReason: BookingStrings.pickTimeToSave.tr(),
        onPressed: _time == null ? null : () => unawaited(_save()),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Text(
            <String>[
              widget.appointment.patientName ?? '',
              ?appointmentDoctorText(widget.appointment),
            ].join(' · '),
            style: context.type.subtitle.copyWith(color: c.textPrimary),
          ),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              for (int i = 0; i < 14; i++)
                _dayChip(DateTime(_today.year, _today.month, _today.day + i), i),
            ],
          ),
          if (_free.isEmpty)
            AppStatusChip(label: DeskStrings.deskChangeNoTimes.tr())
          else
            Wrap(
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s8,
              children: <Widget>[
                for (final FreeTime t in _free)
                  AppChip(
                    key: ValueKey<String>('change_time_${t.startsMin}'),
                    label: deskClock(t.startsMin),
                    selected: _time == t,
                    onPressed: () => setState(() => _time = t),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _dayChip(DateTime d, int i) => AppChip(
    label: switch (i) {
      0 => DeskStrings.deskCallToday.tr(),
      1 => DeskStrings.deskCallTomorrow.tr(),
      _ => '${TimeStrings.weekday(d.weekday).tr()} ${d.day}',
    },
    selected: d == _day,
    onPressed: () {
      setState(() {
        _day = d;
        _time = null;
      });
      _watch();
    },
  );
}
