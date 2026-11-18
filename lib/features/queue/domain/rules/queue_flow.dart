import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/rules/queue_rules.dart';

/// The one source of truth for a doctor's line and for what each step does to it. The Desk, the
/// Queue tab and the room screen all read the line from here, and every write that moves a patient
/// in or out of the room goes through the queue's room writer, which follows these rules.
///
/// The steps, and the ticket stages they start from:
///
/// | step        | from              | ticket →   | appointment → | ready signal   |
/// |-------------|-------------------|------------|---------------|----------------|
/// | call        | waiting           | called     | (arrived)     | –              |
/// | call later  | called            | waiting    | (arrived)     | –              |
/// | send in     | waiting, called   | in room    | in room       | cleared        |
/// | out         | in room           | done       | done          | kept           |
/// | left        | waiting, called   | left       | did not come  | –              |
/// | undo arrival| waiting           | undone     | booked        | –              |
///
/// "Next in" is "out" for the patient inside (if any) plus "send in" for the head of the line, in
/// one transaction. Send in, out, left and Next in can be undone for 5 seconds; undo puts the
/// tickets, the appointments and the ready signal back exactly as they were.
enum QueueStep { call, callLater, sendIn, out, left, undoArrival, move, urgent }

abstract class QueueSteps {
  /// How long a room change can be undone.
  static const Duration undoWindow = Duration(seconds: 5);

  static bool allowed(TicketStatus s, QueueStep step) => switch (step) {
    QueueStep.call => s == TicketStatus.waiting,
    QueueStep.callLater => s == TicketStatus.called,
    QueueStep.sendIn => s == TicketStatus.waiting || s == TicketStatus.called,
    QueueStep.out => s == TicketStatus.inRoom,
    QueueStep.left => s == TicketStatus.waiting || s == TicketStatus.called,
    QueueStep.undoArrival => s == TicketStatus.waiting,
    QueueStep.move => s == TicketStatus.waiting,
    QueueStep.urgent => s == TicketStatus.waiting,
  };
}

/// A doctor's line: who is inside, and who is next.
abstract class QueueLine {
  static List<TicketEntity> _of(Iterable<TicketEntity> all, String doctorId, TicketStatus s) =>
      all.where((TicketEntity t) => t.doctorId == doctorId && t.status == s).toList();

  /// The waiting patients only, in the doctor's order (urgent first, then by the doctor's
  /// `queue_rule`; a patient moved by hand keeps the place given). Moves work on this list.
  static List<TicketEntity> waiting(
    Iterable<TicketEntity> all,
    String doctorId,
    QueueRule rule,
    int clinicMinute,
  ) => QueueOrder.of(_of(all, doctorId, TicketStatus.waiting), rule, clinicMinute);

  /// Everyone still to go in, in the order they go in: patients already called first (they are on
  /// their way to the room, earliest call first), then the waiting list in order.
  static List<TicketEntity> of(
    Iterable<TicketEntity> all,
    String doctorId,
    QueueRule rule,
    int clinicMinute,
  ) {
    final List<TicketEntity> called = _of(all, doctorId, TicketStatus.called)
      ..sort((TicketEntity a, TicketEntity b) {
        final DateTime x = a.calledAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final DateTime y = b.calledAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final int c = x.compareTo(y);
        return c != 0
            ? c
            : TicketNumber.serialOf(a.ticketNo).compareTo(TicketNumber.serialOf(b.ticketNo));
      });
    return <TicketEntity>[...called, ...waiting(all, doctorId, rule, clinicMinute)];
  }

  /// The patient "Next in" takes; null when nobody is waiting.
  static TicketEntity? next(
    Iterable<TicketEntity> all,
    String doctorId,
    QueueRule rule,
    int clinicMinute,
  ) {
    final List<TicketEntity> l = of(all, doctorId, rule, clinicMinute);
    return l.isEmpty ? null : l.first;
  }

  /// The patient inside the doctor's room, if any.
  static TicketEntity? inRoom(Iterable<TicketEntity> all, String doctorId) {
    final List<TicketEntity> l = _of(all, doctorId, TicketStatus.inRoom);
    return l.isEmpty ? null : l.first;
  }

  /// "Waiting N" on every screen: everyone still to go in (called or waiting).
  static int count(Iterable<TicketEntity> all, String doctorId) => all
      .where(
        (TicketEntity t) =>
            t.doctorId == doctorId &&
            (t.status == TicketStatus.waiting || t.status == TicketStatus.called),
      )
      .length;
}

/// A ticket as every screen names it: `A-12 · Mona Ali` (the number alone when there is no name).
String ticketLabel(TicketEntity t) {
  final String name = (t.patientName ?? '').trim();
  return name.isEmpty ? t.ticketNo : '${t.ticketNo} · $name';
}

/// What the room writer did with a plan.
sealed class NextInResult {
  const NextInResult();
}

class Done extends NextInResult {
  const Done(this.undo);

  /// Token for the 5-second Undo.
  final String undo;
}

/// Another PC (or the doctor) changed the room first: nothing was written.
class Changed extends NextInResult {
  const Changed();
}

class QueueEmpty extends NextInResult {
  const QueueEmpty();
}

/// One room change: the in-room ticket goes out and/or one patient goes in.
class NextInPlan {
  const NextInPlan({
    required this.doctorId,
    this.outgoing,
    this.incoming,
    this.expectedInRoomTicketId,
    this.clearRoomSignal = false,
    this.mismatch = false,
  });

  final String doctorId;
  final TicketEntity? outgoing;
  final TicketEntity? incoming;

  /// The in-room ticket the screen showed; the writer re-checks it.
  final String? expectedInRoomTicketId;

  /// The doctor's "ready" signal is on and goes off as the patient goes in.
  final bool clearRoomSignal;

  /// The screen was stale: another PC moved the room.
  final bool mismatch;

  bool get isEmpty => incoming == null && outgoing == null;
}

/// Plans a room change for [doctorId] from today's [tickets] (pure).
///
/// [expectedInRoomTicketId] is the in-room ticket the screen showed: when it is not the one inside
/// now, the plan is a mismatch and nothing is written. With [sendIn] null the head of the line
/// goes in ("Next in"); with a ticket id that patient goes in instead ("Send in" from the Queue
/// tab). With [takeNext] false nobody goes in ("Out").
NextInPlan planRoom({
  required Iterable<TicketEntity> tickets,
  required String doctorId,
  required String? expectedInRoomTicketId,
  required QueueRule rule,
  required int clinicMinute,
  bool signalReady = false,
  String? sendIn,
  bool takeNext = true,
}) {
  final TicketEntity? current = QueueLine.inRoom(tickets, doctorId);
  NextInPlan stale() => NextInPlan(
    doctorId: doctorId,
    expectedInRoomTicketId: expectedInRoomTicketId,
    mismatch: true,
  );
  if (current?.id != expectedInRoomTicketId) {
    return stale();
  }
  TicketEntity? incoming;
  if (takeNext) {
    if (sendIn == null) {
      incoming = QueueLine.next(tickets, doctorId, rule, clinicMinute);
    } else {
      for (final TicketEntity t in tickets) {
        if (t.id == sendIn) {
          incoming = t;
        }
      }
      if (incoming == null ||
          incoming.doctorId != doctorId ||
          !QueueSteps.allowed(incoming.status, QueueStep.sendIn)) {
        return stale();
      }
    }
  }
  return NextInPlan(
    doctorId: doctorId,
    outgoing: current,
    incoming: incoming,
    expectedInRoomTicketId: expectedInRoomTicketId,
    clearRoomSignal: incoming != null && signalReady,
  );
}
