import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

abstract class TicketNumber {
  /// `A-12`: the PC's code and its serial of the day (research R4).
  static String format(String deviceCode, int serial) => '$deviceCode-$serial';

  static int serialOf(String ticketNo) => int.tryParse(ticketNo.split('-').last) ?? 0;
}

abstract class DueKey {
  /// When the patient is due: the booked start if they came within [lateAfterMin], else the
  /// arrival minute. Walk-ins are due at arrival.
  static ({double key, bool onTime}) at({
    required AppointmentEntity a,
    required ClinicNow arrival,
    required int lateAfterMin,
  }) {
    // Period and walk-in bookings have no clock time: they queue by arrival. Booking order
    // queues by the number the patient holds (a late arrival is re-placed in US2).
    if (a.bookingMode == AppointmentBookingMode.bookingOrder && a.bookingNo != null) {
      return (key: a.bookingNo!.toDouble(), onTime: true);
    }
    if (a.bookingMode == AppointmentBookingMode.period ||
        a.bookingMode == AppointmentBookingMode.walkIn) {
      return (key: arrival.minutes.toDouble(), onTime: false);
    }
    final int? start = a.startsMin;
    if (start != null && !a.isWalkIn && arrival.minutes <= start + lateAfterMin) {
      return (key: start.toDouble(), onTime: true);
    }
    return (key: arrival.minutes.toDouble(), onTime: false);
  }
}

abstract class QueueOrder {
  /// Booked patients the rule puts first are shifted below every arrival minute.
  static const double _bookedFirst = 10000;

  /// The ticket's place on one scale for [rule] at [clinicMinute] (research R3). A ticket placed
  /// by hand stores its key on this scale already, so it is used as it is.
  static double effectiveKey(TicketEntity t, QueueRule rule, int clinicMinute) {
    if (t.pinned) {
      return t.dueKey;
    }
    final bool first = switch (rule) {
      QueueRule.firstDue => false,
      QueueRule.bookedWhenDue => t.bookedOnTime && t.dueKey <= clinicMinute,
      QueueRule.bookedAlways => t.bookedOnTime,
    };
    return first ? t.dueKey - _bookedFirst : t.dueKey;
  }

  /// The waiting list in the order the doctor sees it (research R3): urgent first, then every
  /// ticket by its effective key; ties go to the earlier ticket number.
  static List<TicketEntity> of(List<TicketEntity> waiting, QueueRule rule, int clinicMinute) {
    int byKey(TicketEntity a, TicketEntity b) {
      final int k = effectiveKey(
        a,
        rule,
        clinicMinute,
      ).compareTo(effectiveKey(b, rule, clinicMinute));
      return k != 0
          ? k
          : TicketNumber.serialOf(a.ticketNo).compareTo(TicketNumber.serialOf(b.ticketNo));
    }

    return <TicketEntity>[
      ...waiting.where((TicketEntity t) => t.urgent).toList()..sort(byKey),
      ...waiting.where((TicketEntity t) => !t.urgent).toList()..sort(byKey),
    ];
  }

  /// A key between two neighbours; an open end is one minute beyond the other.
  static double keyBetween(double? before, double? after) {
    if (before == null && after == null) {
      return 0;
    }
    if (before == null) {
      return after! - 1;
    }
    if (after == null) {
      return before + 1;
    }
    return (before + after) / 2;
  }

  /// "Called again later": the key that puts [t] just after the next patient of [ordered] (the
  /// doctor's waiting list in order, without [t]).
  static double afterNext(List<TicketEntity> ordered, TicketEntity t, QueueRule rule, int minute) =>
      afterN(ordered, t, 1, rule, minute);

  /// "Not here": the key that puts [t] after the next [n] patients of [ordered] (the doctor's
  /// waiting list in order); at the end of the line when fewer are waiting. [n] below 1 counts as 1.
  static double afterN(
    List<TicketEntity> ordered,
    TicketEntity t,
    int n,
    QueueRule rule,
    int minute,
  ) {
    final List<TicketEntity> others = ordered.where((TicketEntity o) => o.id != t.id).toList();
    if (others.isEmpty) {
      return effectiveKey(t, rule, minute);
    }
    final int after = (n < 1 ? 1 : n) > others.length ? others.length : (n < 1 ? 1 : n);
    final double before = effectiveKey(others[after - 1], rule, minute);
    final double? next = after < others.length ? effectiveKey(others[after], rule, minute) : null;
    return keyBetween(before, next);
  }

  /// "Put at the end of the line": after everyone waiting now.
  static double atEnd(List<TicketEntity> ordered, TicketEntity t, QueueRule rule, int minute) =>
      afterN(ordered, t, ordered.length, rule, minute);
}

/// The "how busy" line of the walk-in step (research R16).
class DoctorBusy {
  const DoctorBusy({required this.waiting, required this.stillBooked, this.nextFreeMin});

  final int waiting;

  /// Booked patients of today who have not arrived yet and are not late past the limit.
  final int stillBooked;

  /// The next minute today with no booking, inside the doctor's hours; null when none.
  final int? nextFreeMin;

  static DoctorBusy of({
    required List<AppointmentEntity> today,
    required List<TicketEntity> tickets,
    required int clinicMinute,
    required BookingSettings settings,
    int? nextFreeMin,
  }) {
    final int waiting = tickets
        .where(
          (TicketEntity t) => t.status == TicketStatus.waiting || t.status == TicketStatus.called,
        )
        .length;
    final int still = today
        .where(
          (AppointmentEntity a) =>
              (a.status == AppointmentStatus.booked || a.status == AppointmentStatus.confirmed) &&
              a.startsMin != null &&
              a.startsMin! + settings.lateAfterMin >= clinicMinute,
        )
        .length;
    return DoctorBusy(waiting: waiting, stillBooked: still, nextFreeMin: nextFreeMin);
  }
}

/// One waiting patient, reduced to what the order rules need.
class QueueInput {
  const QueueInput({
    required this.id,
    required this.arrivedMin,
    this.bookingNo,
    this.startsMin,
    this.urgent = false,
    this.walkIn = false,
  });

  final String id;
  final int arrivedMin;
  final int? bookingNo;
  final int? startsMin;
  final bool urgent;
  final bool walkIn;
}

/// The doctor's day as the order rules see it.
class QueueContext {
  const QueueContext({
    required this.policy,
    this.inRoomNo,
    this.doneNos = const <int>[],
    this.queueRule = QueueRule.firstDue,
    this.nowMin = 0,
    this.lateAfterMin = 15,
  });

  final BookingPolicy policy;
  final int? inRoomNo;
  final List<int> doneNos;
  final QueueRule queueRule;
  final int nowMin;
  final int lateAfterMin;

  /// The number being seen now; when nobody is in the room, the highest number already done.
  int get currentNo {
    if (inRoomNo != null) {
      return inRoomNo!;
    }
    int top = 0;
    for (final int n in doneNos) {
      if (n > top) {
        top = n;
      }
    }
    return top;
  }
}

/// The order key of [t] for the doctor's policy (smaller is earlier). Urgent is handled apart,
/// by [orderQueue].
double dueKeyFor(QueueInput t, QueueContext ctx) {
  switch (ctx.policy) {
    case BookingPolicy.bookingOrder:
      final int no = t.bookingNo ?? 100000;
      return isArrivedLate(t, ctx) ? no - 100000.0 : no.toDouble();
    case BookingPolicy.period:
    case BookingPolicy.walkIn:
      return t.arrivedMin.toDouble();
    case BookingPolicy.fixedTime:
    case BookingPolicy.mixed:
      final int? start = t.startsMin;
      final bool onTime = start != null && !t.walkIn && t.arrivedMin <= start + ctx.lateAfterMin;
      final double key = onTime ? start.toDouble() : t.arrivedMin.toDouble();
      final bool first = switch (ctx.queueRule) {
        QueueRule.firstDue => false,
        QueueRule.bookedWhenDue => onTime && key <= ctx.nowMin,
        QueueRule.bookedAlways => onTime,
      };
      return first ? key - 10000 : key;
  }
}

/// Booking order: the patient's number is already behind the one being seen (or done), so they
/// arrived late and go right after the current patient.
bool isArrivedLate(QueueInput t, QueueContext ctx) {
  final int? no = t.bookingNo;
  if (ctx.policy != BookingPolicy.bookingOrder || no == null) {
    return false;
  }
  return no < ctx.currentNo && !ctx.doneNos.contains(no);
}

/// The waiting list in order: urgent first, then by [dueKeyFor]; ties by booking number, then id.
List<QueueInput> orderQueue(List<QueueInput> waiting, QueueContext ctx) {
  int by(QueueInput a, QueueInput b) {
    final int u = (b.urgent ? 1 : 0) - (a.urgent ? 1 : 0);
    if (u != 0) {
      return u;
    }
    final int k = dueKeyFor(a, ctx).compareTo(dueKeyFor(b, ctx));
    if (k != 0) {
      return k;
    }
    final int n = (a.bookingNo ?? 0).compareTo(b.bookingNo ?? 0);
    return n != 0 ? n : a.id.compareTo(b.id);
  }

  return <QueueInput>[...waiting]..sort(by);
}
