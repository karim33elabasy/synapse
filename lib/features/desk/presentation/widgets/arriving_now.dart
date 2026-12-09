import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/presentation/widgets/website_mark.dart';
import 'package:synapse/features/desk/presentation/widgets/desk_block.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/covered_for_label.dart';
import 'package:synapse/features/instalments/presentation/instalment_widgets.dart';

/// Appointments due within this many minutes appear in "Arriving now".
const int kArrivingWindowMin = 30;

/// Booked or confirmed appointments due within the window, soonest first.
List<AppointmentEntity> arrivingNow(List<AppointmentEntity> appts, int clinicMinute) {
  final List<AppointmentEntity> out =
      <AppointmentEntity>[
        for (final AppointmentEntity a in appts)
          if ((a.status == AppointmentStatus.booked || a.status == AppointmentStatus.confirmed) &&
              a.dueMin != null &&
              a.dueMin! - clinicMinute <= kArrivingWindowMin)
            a,
      ]..sort((AppointmentEntity a, AppointmentEntity b) {
        final int byTime = a.dueMin!.compareTo(b.dueMin!);
        return byTime != 0 ? byTime : (a.bookingNo ?? 0).compareTo(b.bookingNo ?? 0);
      });
  return out;
}

/// Who is due now: the time, the patient, the doctor, and one "Arrived" button.
class ArrivingNow extends StatelessWidget {
  const ArrivingNow({required this.items, required this.onArrived, this.clinicMinute, super.key});

  final List<AppointmentEntity> items;
  final ValueChanged<AppointmentEntity> onArrived;

  /// The clinic's minute of the day; rows past their time show "Late".
  final int? clinicMinute;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return DeskBlock(
      key: const ValueKey<String>('arriving_now'),
      title: DeskStrings.deskArrivingNow.tr(),
      icon: AppIcons.clock,
      iconTone: context.colors.tag(1),
      emptyText: DeskStrings.deskArrivingEmpty.tr(),
      emptyKey: const ValueKey<String>('arriving_now_empty'),
      children: <Widget>[
        for (final AppointmentEntity a in items)
          DeskRow(
            key: ValueKey<String>('arriving_${a.id}'),
            leading: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  // A shift booking shows its turn number and the shift's start.
                  <String>[
                    if (a.startsMin == null && a.bookingNo != null) '#${a.bookingNo}',
                    deskClock(a.dueMin!),
                  ].join(' · '),
                  style: context.type
                      .numeric(context.type.bodyStrong)
                      .copyWith(color: c.textPrimary),
                ),
                if (clinicMinute != null && a.startsMin != null && a.startsMin! < clinicMinute!)
                  AppStatusChip(label: DeskStrings.deskLateChip.tr(), tone: AppTone.warning),
                // specs/032 §D: "عليه قسط مستحق" with Collect on a tap.
                InstalmentDueChip(contactId: a.contactId),
              ],
            ),
            title: a.patientName ?? '',
            subtitle: <String>[?appointmentDoctorText(a), ?websiteMark(a)].join(' · '),
            trailing: AppButton(
              key: ValueKey<String>('arrived_${a.id}'),
              label: DeskStrings.deskArrived.tr(),
              variant: AppButtonVariant.soft,
              size: AppButtonSize.lg,
              onPressed: () => onArrived(a),
            ),
          ),
      ],
    );
  }
}
