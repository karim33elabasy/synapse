import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/strings/queue_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/presentation/widgets/ticket_status.dart';

/// One doctor at the desk: who is in, who was called, who is next, and the buttons that move the
/// room. "Next" only calls; "Went in ✓" / "Not here ✗" on the called patient say what really
/// happened. Nothing waits for paperwork: "Out" sends the patient to "To pay" and frees the room.
class DoctorCard extends StatelessWidget {
  const DoctorCard({
    required this.doctorId,
    required this.name,
    required this.waiting,
    required this.onNextIn,
    this.nextInBlocked = false,
    required this.onOut,
    this.room,
    this.inRoomName,
    this.nextTicketNo,
    this.ready = false,
    this.periodLoad,
    this.openConflicts = 0,
    this.onOpenConflict,
    this.waitingForServices = false,
    this.nextName,
    this.onOpenDay,
    this.selected = false,
    this.enterHint = false,
    this.nextCalled = false,
    this.onOpenQueue,
    this.dayStatus,
    this.calledName,
    this.onWentIn,
    this.onNotHere,
    this.onUndoInRoom,
    this.onUndoCalled,
    this.onUndoNext,
    this.menu,
    this.payLine,
    super.key,
  });

  /// The card's menu ("Doctor arrived" and its Undo, specs/015 T027); null shows none.
  final Widget? menu;

  /// "Due 1,450 · Pay" once the doctor's day is over (specs/015 T033); null shows none.
  final Widget? payLine;

  /// "Undo last step" on the patient inside, the called one and the next one (any time today).
  final VoidCallback? onUndoInRoom;
  final VoidCallback? onUndoCalled;
  final VoidCallback? onUndoNext;

  /// The patient called and not confirmed yet (`A-12 · Mona`), with the two answers.
  final String? calledName;
  final VoidCallback? onWentIn;
  final VoidCallback? onNotHere;

  /// Today's override as a chip: "Bookings closed", "Max 20", "Leaves 3:00 pm" (specs/011).
  final (String, AppTone)? dayStatus;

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

  /// The doctor is marked away today: "Next" is off.
  final bool nextInBlocked;
  final VoidCallback onOut;

  /// The next patient's name, shown beside the ticket number.
  final String? nextName;

  /// Opens "Dr X today" (the list button; the page also opens it on a tap of the card).
  final VoidCallback? onOpenDay;

  /// The doctor F2, F3 and Enter act on.
  final bool selected;

  /// Shows that Enter presses "Next" on this card.
  final bool enterHint;

  /// The next patient was already called (from the Queue tab) and is on the way in.
  final bool nextCalled;

  /// Opens this doctor's line in the Queue tab (moves, urgent, call later, undo arrival).
  final VoidCallback? onOpenQueue;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Container(
      key: ValueKey<String>('doctor_card_$doctorId'),
      padding: const EdgeInsets.all(AppSizes.s16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppSizes.r12),
        border: Border.all(color: selected ? c.primary : c.border, width: selected ? 2 : 1),
      ),
      // The pay line brings its own space above it, so a card without one keeps its height.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[_main(context), ?payLine],
      ),
    );
  }

  Widget _main(BuildContext context) {
    final AppColors c = context.colors;
    final bool full = periodLoad != null && periodLoad!.$1 >= periodLoad!.$2;
    final String roomLabel = '· ${room ?? ''}';
    final String next = <String>[?nextTicketNo, ?nextName].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s8,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Wrap(
                spacing: AppSizes.s8,
                runSpacing: AppSizes.s4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(name, style: context.type.subtitle.copyWith(color: c.textPrimary)),
                  if (room != null && room!.isNotEmpty)
                    Text(roomLabel, style: context.type.caption.copyWith(color: c.textSecondary)),
                  if (ready)
                    AppStatusChip(
                      key: ValueKey<String>('doctor_ready_$doctorId'),
                      label: DeskStrings.deskReady.tr(),
                      tone: AppTone.success,
                    ),
                  if (dayStatus != null)
                    AppStatusChip(
                      key: ValueKey<String>('doctor_day_status_$doctorId'),
                      label: dayStatus!.$1,
                      tone: dayStatus!.$2,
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
            ),
            if (onOpenDay != null)
              AppButton(
                key: ValueKey<String>('doctor_day_$doctorId'),
                label: DeskStrings.deskCardToday.tr(),
                icon: AppIcons.calendar,
                variant: AppButtonVariant.ghost,
                onPressed: onOpenDay,
              ),
            if (onOpenQueue != null)
              AppIconButton(
                key: ValueKey<String>('doctor_queue_$doctorId'),
                icon: AppIcons.queue,
                tooltip: DeskStrings.deskOpenQueue.tr(),
                onPressed: onOpenQueue,
              ),
            ?menu,
          ],
        ),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                inRoomName == null
                    ? DeskStrings.deskRoomFree.tr()
                    : '${DeskStrings.deskInRoom.tr()}: $inRoomName',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: inRoomName == null
                    ? context.type.body.copyWith(color: c.textSecondary)
                    : context.type.bodyStrong.copyWith(color: c.textPrimary),
              ),
            ),
            if (inRoomName != null && onUndoInRoom != null)
              _UndoButton(id: 'in_room_$doctorId', onPressed: onUndoInRoom),
          ],
        ),
        if (calledName != null)
          Wrap(
            key: ValueKey<String>('doctor_called_$doctorId'),
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                DeskStrings.deskCalledLine.tr(args: <String>[calledName!]),
                style: context.type.bodyStrong.copyWith(color: c.textPrimary),
              ),
              AppButton(
                key: ValueKey<String>('went_in_$doctorId'),
                label: DeskStrings.deskWentIn.tr(),
                variant: AppButtonVariant.secondary,
                onPressed: onWentIn,
              ),
              AppButton(
                key: ValueKey<String>('not_here_$doctorId'),
                label: DeskStrings.deskNotHere.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: onNotHere,
              ),
              if (onUndoCalled != null)
                _UndoButton(id: 'called_$doctorId', onPressed: onUndoCalled),
            ],
          ),
        Wrap(
          spacing: AppSizes.s12,
          runSpacing: AppSizes.s4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            if (next.isNotEmpty)
              Text(
                DeskStrings.deskNext.tr(args: <String>[next]),
                style: context.type.caption.copyWith(color: c.textPrimary),
              ),
            if (next.isNotEmpty && nextCalled)
              TicketStatusChip(
                key: ValueKey<String>('doctor_next_called_$doctorId'),
                status: TicketStatus.called,
              ),
            if (next.isNotEmpty && onUndoNext != null)
              _UndoButton(id: 'next_$doctorId', onPressed: onUndoNext),
            Text(
              DeskStrings.deskWaiting.tr(args: <String>['$waiting']),
              style: context.type.caption.copyWith(color: c.textSecondary),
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
            Expanded(
              child: AppButton(
                key: ValueKey<String>('next_in_$doctorId'),
                label: DeskStrings.deskCallNext.tr(),
                size: AppButtonSize.lg,
                expand: true,
                shortcutHint: enterHint ? 'Enter' : null,
                disabledReason: QueueStrings.doctorAway.tr(),
                onPressed: nextInBlocked ? null : onNextIn,
              ),
            ),
            AppButton(
              key: ValueKey<String>('out_$doctorId'),
              label: DeskStrings.deskOut.tr(),
              variant: AppButtonVariant.secondary,
              size: AppButtonSize.lg,
              onPressed: inRoomName == null ? null : onOut,
            ),
          ],
        ),
      ],
    );
  }
}

/// "Undo last step" on one patient of the card: a small icon with its words as the tooltip.
class _UndoButton extends StatelessWidget {
  const _UndoButton({required this.id, required this.onPressed});

  final String id;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => AppIconButton(
    key: ValueKey<String>('undo_step_$id'),
    icon: AppIcons.undo,
    tooltip: DeskStrings.deskUndoLast.tr(),
    onPressed: onPressed,
  );
}
