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
    final int? start = a.startsMin;
    if (start != null &&
        a.kind != AppointmentKind.walkIn &&
        arrival.minutes <= start + lateAfterMin) {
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
  static double afterNext(List<TicketEntity> ordered, TicketEntity t, QueueRule rule, int minute) {
    final List<TicketEntity> others = ordered.where((TicketEntity o) => o.id != t.id).toList();
    if (others.isEmpty) {
      return effectiveKey(t, rule, minute);
    }
    final double next = effectiveKey(others.first, rule, minute);
    final double? afterThat = others.length > 1 ? effectiveKey(others[1], rule, minute) : null;
    return keyBetween(next, afterThat);
  }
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
