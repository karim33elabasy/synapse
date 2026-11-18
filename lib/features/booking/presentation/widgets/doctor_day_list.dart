import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/presentation/widgets/patient_appointments_section.dart';

/// The chosen doctor's bookings of the chosen day, read-only, inside the Book sheet: reception answers
/// "what does Dr X have today?" without leaving the sheet. A long day starts closed.
class DoctorDayList extends StatefulWidget {
  const DoctorDayList({
    required this.appointments,
    required this.doctorName,
    required this.dayText,
    required this.clock,
    super.key,
  });

  /// Live bookings in the order they will be seen.
  final List<AppointmentEntity> appointments;
  final String doctorName;
  final String dayText;
  final String Function(int minutes) clock;

  /// More rows than this and the list starts closed.
  static const int openUpTo = 4;

  @override
  State<DoctorDayList> createState() => _DoctorDayListState();
}

class _DoctorDayListState extends State<DoctorDayList> {
  /// Reception's own choice; null follows the length of the day.
  bool? _open;

  String _when(AppointmentEntity a) => a.startsMin != null
      ? widget.clock(a.startsMin!)
      : a.bookingNo != null
      ? BookingStrings.bookingNo.tr(args: <String>['${a.bookingNo}'])
      : '';

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final List<AppointmentEntity> list = widget.appointments;
    if (list.isEmpty) {
      return Text(
        BookingStrings.doctorDayNone.tr(args: <String>[widget.doctorName, widget.dayText]),
        key: const ValueKey<String>('book_doctor_day_none'),
        style: context.type.caption,
      );
    }
    final bool open = _open ?? list.length <= DoctorDayList.openUpTo;
    return AppCard(
      padding: const EdgeInsets.all(AppSizes.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          AppPressable(
            key: const ValueKey<String>('book_doctor_day'),
            onPressed: () => setState(() => _open = !open),
            semanticLabel: (open ? BookingStrings.doctorDayHide : BookingStrings.doctorDayShow)
                .tr(),
            builder: (BuildContext _, PressState _) => Row(
              spacing: AppSizes.s8,
              children: <Widget>[
                Expanded(
                  child: Text(
                    BookingStrings.doctorDayTitle.tr(
                      args: <String>[widget.doctorName, widget.dayText, '${list.length}'],
                    ),
                    style: context.type.bodyStrong,
                  ),
                ),
                Text(
                  (open ? BookingStrings.doctorDayHide : BookingStrings.doctorDayShow).tr(),
                  style: context.type.label.copyWith(color: c.primary),
                ),
                Icon(
                  open ? AppIcons.chevronsUpDown : AppIcons.chevronDown,
                  size: AppSizes.s16,
                  color: c.primary,
                ),
              ],
            ),
          ),
          if (open)
            for (final AppointmentEntity a in list)
              Row(
                key: ValueKey<String>('book_doctor_day_${a.id}'),
                spacing: AppSizes.s8,
                children: <Widget>[
                  SizedBox(
                    width: 76,
                    child: Text(_when(a), style: context.type.label.copyWith(color: c.textPrimary)),
                  ),
                  Expanded(
                    child: Text(
                      a.patientName ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.body,
                    ),
                  ),
                  AppStatusChip(
                    label: appointmentStatusLabel(a.status),
                    tone: appointmentStatusTone(a.status),
                  ),
                ],
              ),
        ],
      ),
    );
  }
}
