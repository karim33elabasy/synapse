import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

/// The 11 kinds, in rank order (research R11).
enum DoNowKind {
  doctorReady('doctor_ready'),
  roomEmpty('room_empty'),
  toPay('to_pay'),
  longWait('long_wait'),
  lateArrival('late_arrival'),
  completeOnArrival('complete_on_arrival'),
  conflictOpen('conflict_open'),
  approvalPending('approval_pending'),
  confirmTomorrow('confirm_tomorrow'),
  syncIssue('sync_issue'),
  cashNotOpened('cash_not_opened');

  const DoNowKind(this.value);
  final String value;
}

/// The one thing the receptionist taps for an item.
enum DoNowAction {
  nextIn,
  collect,
  call,
  arrived,
  completeProfile,
  openConflict,
  openApproval,
  confirm,
  openSyncIssue,
  openCash,
}

class DoNowItem {
  const DoNowItem({
    required this.kind,
    required this.subjectId,
    required this.action,
    required this.since,
    this.label,
  });

  final DoNowKind kind;
  final String subjectId;
  final DoNowAction action;
  final DateTime since;
  final String? label;

  /// Stable: the same cause keeps the same id, so the list does not flicker.
  String get id => '${kind.value}:$subjectId';
}

/// What to do now, derived from the snapshot (research R11). An item vanishes with its cause.
List<DoNowItem> doNow(DeskSnapshot s, BookingSettings settings) {
  final List<DoNowItem> out = <DoNowItem>[];
  final Set<String> readyDoctors = <String>{};

  for (final DoctorLite d in s.doctors) {
    final bool waiting = s.ticketsOf(d.id, TicketStatus.waiting).isNotEmpty;
    final signal = s.signalOf(d.id);
    if (signal != null && waiting) {
      readyDoctors.add(d.id);
      out.add(
        DoNowItem(
          kind: DoNowKind.doctorReady,
          subjectId: d.id,
          action: DoNowAction.nextIn,
          since: signal.readyAt,
          label: d.name,
        ),
      );
    }
  }
  for (final DoctorLite d in s.doctors) {
    if (readyDoctors.contains(d.id) || s.inRoomOf(d.id) != null) {
      continue;
    }
    final List<TicketEntity> waiting = s.ticketsOf(d.id, TicketStatus.waiting);
    if (waiting.isNotEmpty && s.ticketsOf(d.id, TicketStatus.called).isEmpty) {
      out.add(
        DoNowItem(
          kind: DoNowKind.roomEmpty,
          subjectId: d.id,
          action: DoNowAction.nextIn,
          since: _earliestArrival(waiting) ?? s.now,
          label: d.name,
        ),
      );
    }
  }
  for (final UnpaidVisit v in toPayVisits(s)) {
    out.add(
      DoNowItem(
        kind: DoNowKind.toPay,
        subjectId: v.visitId,
        action: DoNowAction.collect,
        since: v.endedAt ?? s.now,
        label: v.patientName,
      ),
    );
  }
  for (final TicketEntity t in s.tickets) {
    if (t.status != TicketStatus.waiting || t.arrivedAt == null) {
      continue;
    }
    if (s.now.difference(t.arrivedAt!).inMinutes > settings.waitLimitMin) {
      out.add(
        DoNowItem(
          kind: DoNowKind.longWait,
          subjectId: t.id,
          action: DoNowAction.call,
          since: t.arrivedAt!,
          label: t.patientName,
        ),
      );
    }
  }
  for (final AppointmentEntity a in s.appts) {
    final int? start = a.startsMin;
    if ((a.status == AppointmentStatus.booked || a.status == AppointmentStatus.confirmed) &&
        start != null &&
        s.clinicMinute > start + settings.lateAfterMin) {
      out.add(
        DoNowItem(
          kind: DoNowKind.lateArrival,
          subjectId: a.id,
          action: DoNowAction.call,
          since: s.now.subtract(Duration(minutes: s.clinicMinute - start)),
          label: a.patientName,
        ),
      );
    }
  }
  for (final TicketEntity t in s.tickets) {
    if (t.status == TicketStatus.waiting && s.needsCompletion.contains(t.contactId)) {
      out.add(
        DoNowItem(
          kind: DoNowKind.completeOnArrival,
          subjectId: t.contactId,
          action: DoNowAction.completeProfile,
          since: t.arrivedAt ?? s.now,
          label: t.patientName,
        ),
      );
    }
  }
  for (final c in s.conflicts) {
    out.add(
      DoNowItem(
        kind: DoNowKind.conflictOpen,
        subjectId: c.id,
        action: DoNowAction.openConflict,
        since: s.now,
      ),
    );
  }
  for (final a in s.approvals) {
    out.add(
      DoNowItem(
        kind: DoNowKind.approvalPending,
        subjectId: a.id,
        action: DoNowAction.openApproval,
        since: a.createdAt,
        label: a.subject,
      ),
    );
  }
  // After 12:00 clinic time the unconfirmed bookings of tomorrow are worth a call.
  if (s.clinicMinute >= 12 * 60) {
    for (final String id in s.unconfirmedTomorrow) {
      out.add(
        DoNowItem(
          kind: DoNowKind.confirmTomorrow,
          subjectId: id,
          action: DoNowAction.confirm,
          since: s.now,
        ),
      );
    }
  }
  for (final String id in s.syncIssueIds) {
    out.add(
      DoNowItem(
        kind: DoNowKind.syncIssue,
        subjectId: id,
        action: DoNowAction.openSyncIssue,
        since: s.now,
      ),
    );
  }
  if (s.cashNotOpened && s.feeDue) {
    out.add(
      DoNowItem(
        kind: DoNowKind.cashNotOpened,
        subjectId: 'drawer',
        action: DoNowAction.openCash,
        since: s.now,
      ),
    );
  }
  // Kind rank first, then the oldest cause.
  out.sort((DoNowItem a, DoNowItem b) {
    final int r = a.kind.index.compareTo(b.kind.index);
    return r != 0 ? r : a.since.compareTo(b.since);
  });
  return out;
}

DateTime? _earliestArrival(List<TicketEntity> l) {
  DateTime? best;
  for (final TicketEntity t in l) {
    final DateTime? a = t.arrivedAt;
    if (a != null && (best == null || a.isBefore(best))) {
      best = a;
    }
  }
  return best;
}

/// Visits that still owe money: items with no invoice, or an invoice with a balance.
List<UnpaidVisit> toPayVisits(DeskSnapshot s) => s.unpaidVisits
    .where((UnpaidVisit v) => v.total > 0 && (!v.hasInvoice || v.balance > 0))
    .toList();
