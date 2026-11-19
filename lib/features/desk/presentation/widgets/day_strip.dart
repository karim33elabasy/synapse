import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';

/// Today's appointments as a strip of dots; extras (over the limit) are ringed.
class DayStrip extends StatelessWidget {
  const DayStrip({required this.appts, super.key});

  final List<AppointmentEntity> appts;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AppCard(
      key: const ValueKey<String>('day_strip'),
      padding: const EdgeInsets.all(AppSizes.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: AppSizes.s12,
        children: <Widget>[
          AppSectionHeader(
            icon: AppIcons.calendar,
            tone: c.tag(1),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  DeskStrings.deskDayStrip.tr(),
                  style: context.type.subtitle.copyWith(color: c.textPrimary),
                ),
                Text(
                  DeskStrings.deskDayStripHint.tr(),
                  style: context.type.caption.copyWith(color: c.textSecondary),
                ),
              ],
            ),
          ),
          Wrap(
            spacing: AppSizes.s4,
            runSpacing: AppSizes.s4,
            children: <Widget>[
              for (final AppointmentEntity a in appts)
                Container(
                  key: ValueKey<String>('strip_${a.id}${a.isExtra ? '_extra' : ''}'),
                  width: AppSizes.s12,
                  height: AppSizes.s12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: a.status == AppointmentStatus.done ? c.border : c.primary,
                    border: a.isExtra ? Border.all(color: c.warning, width: 2) : null,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
