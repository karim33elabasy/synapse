import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';

/// Appointments due within this many minutes appear in "Arriving now".
const int kArrivingWindowMin = 30;

/// Booked or confirmed appointments due within the window, soonest first.
List<AppointmentEntity> arrivingNow(List<AppointmentEntity> appts, int clinicMinute) {
  final List<AppointmentEntity> out = <AppointmentEntity>[
    for (final AppointmentEntity a in appts)
      if ((a.status == AppointmentStatus.booked || a.status == AppointmentStatus.confirmed) &&
          a.startsMin != null &&
          a.startsMin! - clinicMinute <= kArrivingWindowMin)
        a,
  ]..sort((AppointmentEntity a, AppointmentEntity b) => a.startsMin!.compareTo(b.startsMin!));
  return out;
}

String _hhmm(int m) =>
    '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

class ArrivingNow extends StatelessWidget {
  const ArrivingNow({required this.items, required this.onArrived, super.key});

  final List<AppointmentEntity> items;
  final ValueChanged<AppointmentEntity> onArrived;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }
    final AppColors c = context.colors;
    return AppCard(
      key: const ValueKey<String>('arriving_now'),
      padding: const EdgeInsets.all(AppSizes.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Text(
            DeskStrings.deskArrivingNow.tr(),
            style: context.type.label.copyWith(color: c.textPrimary),
          ),
          for (final AppointmentEntity a in items)
            Row(
              key: ValueKey<String>('arriving_${a.id}'),
              spacing: AppSizes.s8,
              children: <Widget>[
                Text(
                  _hhmm(a.startsMin!),
                  style: context.type.caption.copyWith(color: c.textSecondary),
                ),
                Expanded(child: Text(a.patientName ?? '', style: context.type.body)),
                AppButton(
                  key: ValueKey<String>('arrived_${a.id}'),
                  label: DeskStrings.deskArrived.tr(),
                  variant: AppButtonVariant.soft,
                  onPressed: () => onArrived(a),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
