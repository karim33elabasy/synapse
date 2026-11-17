import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';

/// One doctor at the desk: who is in, who is next, and the two buttons that move the room.
class DoctorCard extends StatelessWidget {
  const DoctorCard({
    required this.doctorId,
    required this.name,
    required this.waiting,
    required this.onNextIn,
    required this.onOut,
    this.room,
    this.inRoomName,
    this.nextTicketNo,
    this.ready = false,
    this.periodLoad,
    this.openConflicts = 0,
    this.onOpenConflict,
    this.waitingForServices = false,
    super.key,
  });

  final String doctorId;
  final String name;
  final String? room;
  final String? inRoomName;
  final String? nextTicketNo;
  final int waiting;
  final bool ready;

  /// `(booked, max)` of the current period, when the doctor books by period.
  final (int, int)? periodLoad;
  final int openConflicts;
  final VoidCallback? onOpenConflict;

  /// `doctor_records` mode: the doctor has not recorded the services yet.
  final bool waitingForServices;
  final VoidCallback onNextIn;
  final VoidCallback onOut;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final bool full = periodLoad != null && periodLoad!.$1 >= periodLoad!.$2;
    return AppCard(
      key: ValueKey<String>('doctor_card_$doctorId'),
      padding: const EdgeInsets.all(AppSizes.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s8,
        children: <Widget>[
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(name, style: context.type.label.copyWith(color: c.textPrimary)),
              if (room != null && room!.isNotEmpty)
                Text('· $room', style: context.type.caption.copyWith(color: c.textSecondary)),
              if (ready)
                AppStatusChip(
                  key: ValueKey<String>('doctor_ready_$doctorId'),
                  label: DeskStrings.deskReady.tr(),
                  tone: AppTone.success,
                ),
              if (periodLoad != null)
                AppStatusChip(
                  key: ValueKey<String>('doctor_load_$doctorId'),
                  label: DeskStrings.deskPeriodLoad.tr(
                    args: <String>['${periodLoad!.$1}', '${periodLoad!.$2}'],
                  ),
                  tone: full ? AppTone.warning : AppTone.neutral,
                ),
              if (openConflicts > 0)
                GestureDetector(
                  onTap: onOpenConflict,
                  child: AppStatusChip(
                    key: ValueKey<String>('doctor_conflict_$doctorId'),
                    label: '$openConflicts',
                    tone: AppTone.danger,
                  ),
                ),
            ],
          ),
          Text(
            inRoomName == null ? '' : '${DeskStrings.deskInRoom.tr()}: $inRoomName',
            style: context.type.body.copyWith(color: c.textPrimary),
          ),
          Wrap(
            spacing: AppSizes.s12,
            children: <Widget>[
              if (nextTicketNo != null)
                Text(
                  DeskStrings.deskNext.tr(args: <String>[nextTicketNo!]),
                  style: context.type.caption,
                ),
              Text(
                DeskStrings.deskWaiting.tr(args: <String>['$waiting']),
                style: context.type.caption,
              ),
            ],
          ),
          if (waitingForServices)
            AppStatusChip(
              key: ValueKey<String>('doctor_services_$doctorId'),
              label: DeskStrings.deskWaitingDoctorServices.tr(),
              tone: AppTone.info,
            ),
          Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              AppButton(
                key: ValueKey<String>('next_in_$doctorId'),
                label: DeskStrings.deskNextIn.tr(),
                onPressed: onNextIn,
              ),
              AppButton(
                key: ValueKey<String>('out_$doctorId'),
                label: DeskStrings.deskOut.tr(),
                variant: AppButtonVariant.secondary,
                onPressed: inRoomName == null ? null : onOut,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
