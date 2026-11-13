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
  static int _byKey(TicketEntity a, TicketEntity b) {
    final int k = a.dueKey.compareTo(b.dueKey);
    return k != 0
        ? k
        : TicketNumber.serialOf(a.ticketNo).compareTo(TicketNumber.serialOf(b.ticketNo));
  }

  /// The waiting list in the order the doctor sees it (research R3): urgent first, then the rule;
  /// tickets placed by hand keep their place by key alone.
  static List<TicketEntity> of(List<TicketEntity> waiting, QueueRule rule, int clinicMinute) {
    final List<TicketEntity> urgent = waiting.where((TicketEntity t) => t.urgent).toList()
      ..sort(_byKey);
    final List<TicketEntity> pinned =
        waiting.where((TicketEntity t) => !t.urgent && t.pinned).toList()..sort(_byKey);
    final List<TicketEntity> rest = waiting
        .where((TicketEntity t) => !t.urgent && !t.pinned)
        .toList();

    bool first(TicketEntity t) => switch (rule) {
      QueueRule.firstDue => false,
      QueueRule.bookedWhenDue => t.bookedOnTime && t.dueKey <= clinicMinute,
      QueueRule.bookedAlways => t.bookedOnTime,
    };
    rest.sort((TicketEntity a, TicketEntity b) {
      final bool fa = first(a);
      final bool fb = first(b);
      if (fa != fb) {
        return fa ? -1 : 1;
      }
      return _byKey(a, b);
    });

    final List<TicketEntity> out = <TicketEntity>[...rest];
    for (final TicketEntity p in pinned) {
      final int i = out.indexWhere((TicketEntity t) => !t.pinned && t.dueKey > p.dueKey);
      out.insert(i < 0 ? out.length : i, p);
    }
    return <TicketEntity>[...urgent, ...out];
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

  /// "Called again later": the key that puts [t] just after the next patient.
  static double afterNext(List<TicketEntity> ordered, TicketEntity t) {
    final List<TicketEntity> others = ordered.where((TicketEntity o) => o.id != t.id).toList();
    final int i = ordered.indexWhere((TicketEntity o) => o.id == t.id);
    final int nextIndex = i < 0 ? 0 : i; // in [others], the patient after t sits where t was
    if (others.isEmpty) {
      return t.dueKey;
    }
    if (nextIndex >= others.length) {
      return keyBetween(others.last.dueKey, null);
    }
    final double next = others[nextIndex].dueKey;
    final double? afterThat = nextIndex + 1 < others.length ? others[nextIndex + 1].dueKey : null;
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
