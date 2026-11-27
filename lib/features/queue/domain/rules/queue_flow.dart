import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/rules/queue_rules.dart';

/// The one source of truth for a doctor's line and for what each step does to it. The Desk, the
/// Queue tab and the room screen all read the line from here, and every write that moves a patient
/// in or out of the room goes through the queue's room writer, which follows these rules.
///
/// "Next" calls; reality confirms. Pressing "Next" never puts anybody in the room: it calls the
/// head of the line aloud. Somebody then confirms what happened ("Went in" / "Not here", by
/// reception on the Desk or by the doctor in the room). Nothing is assumed unless the same button
/// is pressed again, which can only mean the called patient went in and is done.
///
/// The steps, and the ticket stages they start from:
///
/// | step         | from              | ticket →   | appointment → | ready signal   |
/// |--------------|-------------------|------------|---------------|----------------|
/// | call         | waiting           | called     | (arrived)     | cleared (Next) |
/// | call later   | called            | waiting    | (arrived)     | –              |
/// | went in      | waiting, called   | in room    | in room       | cleared        |
/// | out          | in room           | done       | done          | kept           |
/// | left         | waiting, called   | left       | did not come  | –              |
/// | undo arrival | waiting, called   | undone     | booked        | –              |
///
/// "Next" for a doctor, in one transaction:
/// 1. the patient in the room (if any) is "out" (done);
/// 2. with nobody in the room, a patient still "called" (nobody confirmed) is taken as gone in and
///    finished: in room at the call time, done now;
/// 3. the head of the line is called (a patient already called is called again).
///
/// "Went in" ([QueueStep.sendIn]) for a called patient is the confirmation; the patient inside, if
/// any, is out at the same moment (one room). Every room change can be undone for 5 seconds; undo
/// puts the tickets, the appointments and the ready signal back exactly as they were.
enum QueueStep { call, callLater, sendIn, out, left, undoArrival, move, urgent }

abstract class QueueSteps {
  /// How long a room change can be undone.
  static const Duration undoWindow = Duration(seconds: 5);

  /// How long Ctrl+Z can still take back this member's last desk action on this PC (review E item 11).
  static const Duration actionUndoWindow = Duration(minutes: 5);

  static bool allowed(TicketStatus s, QueueStep step) => switch (step) {
    QueueStep.call => s == TicketStatus.waiting,
    QueueStep.callLater => s == TicketStatus.called,
    QueueStep.sendIn => s == TicketStatus.waiting || s == TicketStatus.called,
    QueueStep.out => s == TicketStatus.inRoom,
    QueueStep.left => s == TicketStatus.waiting || s == TicketStatus.called,
    QueueStep.undoArrival => s == TicketStatus.waiting || s == TicketStatus.called,
    QueueStep.move => s == TicketStatus.waiting,
    QueueStep.urgent => s == TicketStatus.waiting,
  };
}

/// "Not here ✗" twice today: reception chooses "end of the line" or "left" instead of the usual
/// "back after N".
bool notHereNeedsChoice(TicketEntity t) => t.missCount >= 1;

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

  /// The head of the line ("Next" calls this patient); null when nobody is waiting.
  static TicketEntity? next(
    Iterable<TicketEntity> all,
    String doctorId,
    QueueRule rule,
    int clinicMinute,
  ) {
    final List<TicketEntity> l = of(all, doctorId, rule, clinicMinute);
    return l.isEmpty ? null : l.first;
  }

  /// The earliest patient called and not confirmed yet; null when nobody is called.
  static TicketEntity? called(Iterable<TicketEntity> all, String doctorId) {
    final List<TicketEntity> l = _of(all, doctorId, TicketStatus.called)
      ..sort(
        (TicketEntity a, TicketEntity b) => (a.calledAt ?? DateTime.fromMillisecondsSinceEpoch(0))
            .compareTo(b.calledAt ?? DateTime.fromMillisecondsSinceEpoch(0)),
      );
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

/// One room change: the in-room ticket goes out and/or one patient goes in or is called.
class NextInPlan {
  const NextInPlan({
    required this.doctorId,
    this.outgoing,
    this.incoming,
    this.assumed,
    this.call = false,
    this.expectedInRoomTicketId,
    this.clearRoomSignal = false,
    this.mismatch = false,
  });

  final String doctorId;
  final TicketEntity? outgoing;

  /// Goes in ("Went in"), or is called when [call] is true ("Next").
  final TicketEntity? incoming;

  /// "Next" pressed while this patient was still called and nobody confirmed: taken as gone in
  /// (at the call time) and finished now.
  final TicketEntity? assumed;

  /// [incoming] is called aloud, not put in the room.
  final bool call;

  /// The in-room ticket the screen showed; the writer re-checks it.
  final String? expectedInRoomTicketId;

  /// The doctor's "ready" signal is on and goes off as the patient is called or goes in.
  final bool clearRoomSignal;

  /// The screen was stale: another PC moved the room.
  final bool mismatch;

  bool get isEmpty => incoming == null && outgoing == null && assumed == null;
}

/// Plans "Next" for [doctorId] (pure): the patient inside goes out, or, with nobody inside, the
/// patient still called is taken as gone in and done; then the head of the line is called.
///
/// [finishRoom] false ("Not here" then call the next one): nobody goes out, nothing is assumed,
/// only the head is called. [skip] is left out of the line (the patient just put back).
NextInPlan planNext({
  required Iterable<TicketEntity> tickets,
  required String doctorId,
  required String? expectedInRoomTicketId,
  required QueueRule rule,
  required int clinicMinute,
  bool signalReady = false,
  bool finishRoom = true,
  String? skip,
}) {
  final TicketEntity? current = QueueLine.inRoom(tickets, doctorId);
  if (current?.id != expectedInRoomTicketId) {
    return NextInPlan(
      doctorId: doctorId,
      expectedInRoomTicketId: expectedInRoomTicketId,
      mismatch: true,
    );
  }
  final Iterable<TicketEntity> rest = tickets.where((TicketEntity t) => t.id != skip);
  final TicketEntity? assumed = finishRoom && current == null
      ? QueueLine.called(rest, doctorId)
      : null;
  final TicketEntity? incoming = QueueLine.next(
    rest.where((TicketEntity t) => t.id != assumed?.id),
    doctorId,
    rule,
    clinicMinute,
  );
  return NextInPlan(
    doctorId: doctorId,
    outgoing: finishRoom ? current : null,
    incoming: incoming,
    assumed: assumed,
    call: true,
    expectedInRoomTicketId: expectedInRoomTicketId,
    clearRoomSignal: incoming != null && signalReady,
  );
}

/// Plans a room change for [doctorId] from today's [tickets] (pure): "Went in" for [sendIn] (the
/// patient inside, if any, goes out at the same moment).
///
/// [expectedInRoomTicketId] is the in-room ticket the screen showed: when it is not the one inside
/// now, the plan is a mismatch and nothing is written. With [sendIn] null the head of the line
/// goes in. With [takeNext] false nobody goes in ("Out").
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
