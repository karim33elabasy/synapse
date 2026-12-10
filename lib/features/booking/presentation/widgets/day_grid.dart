import 'dart:math';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/entities/doctor_hours.dart';
import 'package:synapse/features/booking/presentation/book_sheet.dart';
import 'package:synapse/features/booking/presentation/widgets/away_label.dart';
import 'package:synapse/features/booking/presentation/widgets/patient_appointments_section.dart';
import 'package:synapse/features/booking/presentation/widgets/website_mark.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';

/// Where a booking was dropped: its new doctor and start minute.
typedef DayGridDrop = Future<void> Function(
  AppointmentEntity appointment,
  String doctorId,
  int startsMin,
);

/// The calendar's day: one column per doctor on a time ruler, the doctor's working hours as a
/// light band, and each booking as a block at its time. A block is dragged to another time or
/// another doctor to move it; the move is checked like any change of time.
///
/// The grid scrolls down through the hours and sideways through the doctors. The doctors' names
/// stay at the top and the time ruler stays at the start, so a booking can always be read.
class DayGrid extends StatefulWidget {
  const DayGrid({
    required this.day,
    required this.doctors,
    required this.appointments,
    required this.hours,
    required this.clashIds,
    required this.isLate,
    required this.onOpen,
    required this.canMove,
    required this.onDrop,
    this.verticalController,
    super.key,
  });

  final DateTime day;
  final List<DoctorEntity> doctors;
  final List<AppointmentEntity> appointments;
  final Map<String, DoctorHours> hours;
  final Set<String> clashIds;
  final bool Function(AppointmentEntity a) isLate;
  final void Function(AppointmentEntity a) onOpen;
  final bool canMove;
  final DayGridDrop onDrop;

  /// Scrolls the hours. The screen passes its own to follow the scroll (the collapsing header).
  final ScrollController? verticalController;

  static const int slotMin = 15;
  static const double slotHeight = 22;
  static const double columnWidth = 220;
  static const double rulerWidth = 64;

  /// The part that scrolls: its height is what the user sees of the day.
  static const ValueKey<String> viewportKey = ValueKey<String>('day_grid_viewport');

  @override
  State<DayGrid> createState() => _DayGridState();
}

class _DayGridState extends State<DayGrid> {
  /// The columns' sideways scroll, and the row of names that follows it.
  final ScrollController _columns = ScrollController();
  final ScrollController _names = ScrollController();

  DateTime get day => widget.day;
  List<DoctorEntity> get doctors => widget.doctors;
  List<AppointmentEntity> get appointments => widget.appointments;
  Map<String, DoctorHours> get hours => widget.hours;
  Set<String> get clashIds => widget.clashIds;
  bool Function(AppointmentEntity a) get isLate => widget.isLate;
  void Function(AppointmentEntity a) get onOpen => widget.onOpen;
  bool get canMove => widget.canMove;
  DayGridDrop get onDrop => widget.onDrop;

  static const int slotMin = DayGrid.slotMin;
  static const double slotHeight = DayGrid.slotHeight;
  static const double columnWidth = DayGrid.columnWidth;
  static const double rulerWidth = DayGrid.rulerWidth;

  @override
  void initState() {
    super.initState();
    _columns.addListener(_followColumns);
  }

  void _followColumns() {
    if (_names.hasClients && _names.offset != _columns.offset) {
      _names.jumpTo(_columns.offset);
    }
  }

  @override
  void dispose() {
    _columns.dispose();
    _names.dispose();
    super.dispose();
  }

  double _y(int minute, int start) => (minute - start) / slotMin * slotHeight;

  List<PeriodEntity> _periods(String doctorId) =>
      hours[doctorId]?.on(day, branchId: null) ?? const <PeriodEntity>[];

  /// The doctor's absence on [day] at any branch, when he is away.
  DoctorDayStatus? _away(String doctorId) {
    final DoctorDayStatus? s = hours[doctorId]?.statusOn(day);
    return s != null && s.isAbsent ? s : null;
  }

  /// "Away · Sick" over the hours the doctor is away.
  Widget _awayBlock(BuildContext context, DoctorDayStatus s, int start, int end) {
    final AppColors c = context.colors;
    final int from = s.hasWindow ? max(start, s.fromMin!) : start;
    final int to = s.hasWindow ? min(end, s.toMin!) : end;
    return PositionedDirectional(
      key: ValueKey<String>('away_${s.doctorId}'),
      top: _y(from, start),
      height: max(slotHeight, _y(to, start) - _y(from, start)),
      start: 0,
      end: 0,
      child: Container(
        padding: const EdgeInsetsDirectional.all(AppSizes.s8),
        color: c.dangerSoft,
        alignment: AlignmentDirectional.topStart,
        child: Text(awayText(s), style: context.type.caption.copyWith(color: c.danger)),
      ),
    );
  }

  /// The hours shown: from the earliest period or booking to the latest, at least 09:00–21:00.
  (int, int) _range() {
    int start = 9 * 60;
    int end = 21 * 60;
    for (final DoctorEntity d in doctors) {
      for (final PeriodEntity p in _periods(d.id)) {
        start = min(start, p.startsMin);
        end = max(end, min(24 * 60, p.startsMin + p.lengthMin));
      }
    }
    for (final AppointmentEntity a in appointments) {
      if (a.startsMin != null && a.endsMin != null) {
        start = min(start, a.startsMin!);
        end = max(end, min(24 * 60, a.endsMin! <= a.startsMin! ? 24 * 60 : a.endsMin!));
      }
    }
    return ((start ~/ 60) * 60, min(24 * 60, ((end + 59) ~/ 60) * 60));
  }

  @override
  Widget build(BuildContext context) {
    final (int start, int end) = _range();
    final double height = _y(end, start);
    final List<AppointmentEntity> walkIns = appointments
        .where((AppointmentEntity a) => a.startsMin == null)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (walkIns.isNotEmpty)
          // One line that scrolls sideways: many walk-ins never push the grid down.
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                spacing: AppSizes.s8,
                children: <Widget>[
                  for (final AppointmentEntity a in walkIns)
                    AppStatusChip(
                      label:
                          '${a.bookingNo != null ? '#${a.bookingNo} · ' : ''}${BookingStrings.walkInNoTime.tr()} · ${a.patientName ?? ''}',
                      tone: appointmentStatusTone(a.status),
                    ),
                ],
              ),
            ),
          ),
        // The doctors' names: they follow the columns sideways and never scroll away.
        Row(
          children: <Widget>[
            const SizedBox(width: rulerWidth),
            Expanded(
              child: IgnorePointer(
                child: SingleChildScrollView(
                  controller: _names,
                  scrollDirection: Axis.horizontal,
                  physics: const NeverScrollableScrollPhysics(),
                  child: Row(
                    children: <Widget>[
                      for (final DoctorEntity d in doctors)
                        Container(
                          width: columnWidth,
                          margin: const EdgeInsetsDirectional.only(end: AppSizes.s8),
                          child: _header(context, d.displayName),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        Expanded(
          child: SingleChildScrollView(
            key: DayGrid.viewportKey,
            controller: widget.verticalController,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // The ruler is outside the sideways scroll, so the time is always in view.
                _ruler(context, start, end, height),
                Expanded(
                  child: SingleChildScrollView(
                    controller: _columns,
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        for (final DoctorEntity d in doctors)
                          _column(context, d, start, end, height),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _header(BuildContext context, String text) => SizedBox(
    height: AppSizes.s32,
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.type.bodyStrong,
      ),
    ),
  );

  Widget _ruler(BuildContext context, int start, int end, double height) {
    final AppColors c = context.colors;
    return SizedBox(
      width: rulerWidth,
      height: height,
      child: Stack(
        children: <Widget>[
          for (int m = start; m < end; m += 60)
            PositionedDirectional(
              top: _y(m, start),
              start: 0,
              end: AppSizes.s8,
              child: Text(
                clockText(m),
                textAlign: TextAlign.end,
                style: context.type.caption.copyWith(color: c.textMuted),
              ),
            ),
        ],
      ),
    );
  }

  Widget _column(BuildContext context, DoctorEntity d, int start, int end, double height) {
    final AppColors c = context.colors;
    final List<AppointmentEntity> mine = appointments
        .where((AppointmentEntity a) => a.doctorId == d.id && a.startsMin != null)
        .toList();
    return Container(
      width: columnWidth,
      margin: const EdgeInsetsDirectional.only(end: AppSizes.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _DropColumn(
            enabled: canMove,
            doctorId: d.id,
            start: start,
            end: end,
            height: height,
            onDrop: onDrop,
            child: Container(
              height: height,
              decoration: BoxDecoration(
                color: c.surfaceSunken,
                borderRadius: BorderRadius.circular(AppSizes.rMd),
                border: Border.all(color: c.border),
              ),
              child: Stack(
                children: <Widget>[
                  // Working hours: a light band.
                  for (final PeriodEntity p in _periods(d.id))
                    PositionedDirectional(
                      top: _y(p.startsMin, start),
                      height:
                          _y(min(24 * 60, p.startsMin + p.lengthMin), start) -
                          _y(p.startsMin, start),
                      start: 0,
                      end: 0,
                      child: ColoredBox(color: c.surface),
                    ),
                  // Hour lines.
                  for (int m = start; m < end; m += 60)
                    PositionedDirectional(
                      top: _y(m, start),
                      start: 0,
                      end: 0,
                      child: Container(height: 1, color: c.border),
                    ),
                  // Away (specs/011): the whole day, or the part of it.
                  if (_away(d.id) case final DoctorDayStatus away)
                    _awayBlock(context, away, start, end),
                  // The bookings.
                  for (final AppointmentEntity a in mine) _block(context, a, start),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _block(BuildContext context, AppointmentEntity a, int start) {
    final int s = a.startsMin!;
    final int e = (a.endsMin == null || a.endsMin! <= s) ? min(24 * 60, s + 30) : a.endsMin!;
    final double top = _y(s, start) + 1;
    final double h = max(slotHeight, _y(e, start) - _y(s, start) - 2);
    final Widget card = _card(context, a, h);
    final bool movable =
        canMove &&
        (a.status == AppointmentStatus.booked || a.status == AppointmentStatus.confirmed);
    return PositionedDirectional(
      top: top,
      start: AppSizes.s4,
      end: AppSizes.s4,
      height: h,
      child: movable
          ? Draggable<AppointmentEntity>(
              key: ValueKey<String>('drag_${a.id}'),
              data: a,
              feedback: Material(
                type: MaterialType.transparency,
                child: SizedBox(width: columnWidth - AppSizes.s8, height: h, child: card),
              ),
              childWhenDragging: Opacity(opacity: 0.35, child: card),
              child: AppPressable(
                key: ValueKey<String>('block_${a.id}'),
                onPressed: () => onOpen(a),
                builder: (BuildContext _, PressState _) => card,
              ),
            )
          : AppPressable(
              key: ValueKey<String>('block_${a.id}'),
              onPressed: () => onOpen(a),
              builder: (BuildContext _, PressState _) => card,
            ),
    );
  }

  Widget _card(BuildContext context, AppointmentEntity a, double h) {
    final AppColors c = context.colors;
    final ({Color fg, Color bg}) tone = toneColors(c, appointmentStatusTone(a.status));
    final bool clash = clashIds.contains(a.id);
    final bool late = isLate(a);
    final String title = '${clockText(a.startsMin!)}  ${a.patientName ?? ''}';
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSizes.s8, vertical: 2),
      decoration: BoxDecoration(
        color: tone.bg,
        borderRadius: BorderRadius.circular(AppSizes.rSm),
        border: BorderDirectional(start: BorderSide(color: clash ? c.danger : tone.fg, width: 3)),
      ),
      // A short booking shows what fits: the lines below are clipped, never overflow.
      child: ClipRect(
        child: OverflowBox(
          alignment: AlignmentDirectional.topStart,
          minHeight: 0,
          maxHeight: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.caption.copyWith(
                  color: c.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (h > 40)
                Text(
                  <String>[
                    // A website request (specs/024): named on the block, not only by its colour.
                    if (a.status.isRequest) BookingStrings.statusRequested.tr(),
                    ?websiteMark(a),
                    ?a.serviceName,
                    if (clash) BookingStrings.clash.tr(),
                    if (late) BookingStrings.late.tr(),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.caption.copyWith(color: clash ? c.danger : tone.fg),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One doctor's column as a drop area: the dragged block's top edge snaps to the nearest slot, and
/// the time it will get is shown while it hovers.
class _DropColumn extends StatefulWidget {
  const _DropColumn({
    required this.enabled,
    required this.doctorId,
    required this.start,
    required this.end,
    required this.height,
    required this.onDrop,
    required this.child,
  });

  final bool enabled;
  final String doctorId;
  final int start;
  final int end;
  final double height;
  final DayGridDrop onDrop;
  final Widget child;

  @override
  State<_DropColumn> createState() => _DropColumnState();
}

class _DropColumnState extends State<_DropColumn> {
  int? _hover;

  /// The minute under the dragged block's top edge ([global] is that edge on screen).
  int? _minuteAt(Offset global) {
    final RenderObject? box = context.findRenderObject();
    if (box is! RenderBox) {
      return null;
    }
    final double dy = box.globalToLocal(global).dy;
    final int slots = (dy / DayGrid.slotHeight).round();
    final int m = widget.start + slots * DayGrid.slotMin;
    return m.clamp(widget.start, widget.end - DayGrid.slotMin);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) {
      return widget.child;
    }
    final AppColors c = context.colors;
    return DragTarget<AppointmentEntity>(
      onMove: (DragTargetDetails<AppointmentEntity> e) {
        final int? m = _minuteAt(e.offset);
        if (m != _hover) {
          setState(() => _hover = m);
        }
      },
      onLeave: (_) => setState(() => _hover = null),
      onAcceptWithDetails: (DragTargetDetails<AppointmentEntity> e) {
        final int? m = _minuteAt(e.offset);
        setState(() => _hover = null);
        if (m != null && !(e.data.doctorId == widget.doctorId && e.data.startsMin == m)) {
          widget.onDrop(e.data, widget.doctorId, m);
        }
      },
      builder: (BuildContext _, List<AppointmentEntity?> candidate, List<dynamic> _) => Stack(
        children: <Widget>[
          widget.child,
          if (candidate.isNotEmpty && _hover != null)
            PositionedDirectional(
              top: (_hover! - widget.start) / DayGrid.slotMin * DayGrid.slotHeight,
              start: 0,
              end: 0,
              child: Container(
                height: 2,
                color: c.primary,
                alignment: AlignmentDirectional.centerEnd,
              ),
            ),
          if (candidate.isNotEmpty && _hover != null)
            PositionedDirectional(
              top: (_hover! - widget.start) / DayGrid.slotMin * DayGrid.slotHeight - 18,
              end: AppSizes.s4,
              child: AppStatusChip(label: clockText(_hover!), tone: AppTone.primary),
            ),
        ],
      ),
    );
  }
}
