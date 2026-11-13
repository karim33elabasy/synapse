import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';

enum AppointmentAction { confirm, arrive, inRoom, done, undoArrival, noShow, cancel, reschedule }

/// The appointment status machine (specs/004 data-model §3).
abstract class AppointmentStatusRules {
  static const Failure _refused = Failure(
    errorMessage: 'status_not_allowed',
    messageKey: 'queue.errors.not_callable',
  );

  /// Null when [action] is allowed from [from], else the failure to show.
  static Failure? can(AppointmentStatus from, AppointmentAction action) {
    final bool waiting = from == AppointmentStatus.booked || from == AppointmentStatus.confirmed;
    final bool ok = switch (action) {
      AppointmentAction.confirm => waiting,
      AppointmentAction.arrive => waiting,
      AppointmentAction.inRoom => from == AppointmentStatus.arrived,
      AppointmentAction.done =>
        from == AppointmentStatus.arrived || from == AppointmentStatus.inRoom,
      AppointmentAction.undoArrival => from == AppointmentStatus.arrived,
      AppointmentAction.noShow => waiting,
      AppointmentAction.cancel => waiting,
      AppointmentAction.reschedule => waiting,
    };
    return ok ? null : _refused;
  }
}

abstract class FollowUp {
  /// A visit on [day] is a follow-up when the patient's last finished visit with the doctor is at
  /// most [days] days before it.
  static bool isFollowUp({DateTime? lastDone, required DateTime day, required int days}) {
    if (lastDone == null || days <= 0) {
      return false;
    }
    final DateTime a = DateTime(lastDone.year, lastDone.month, lastDone.day);
    final DateTime b = DateTime(day.year, day.month, day.day);
    final int diff = b.difference(a).inDays;
    return diff >= 0 && diff <= days;
  }
}

abstract class NextWorkingDay {
  /// The first day after [today] (within two weeks) that has bookings: "Confirm tomorrow" skips
  /// the weekend by itself (research R13). Null when nothing is booked.
  static DateTime? of({required DateTime today, required Set<DateTime> bookedDays}) {
    final Set<DateTime> days = <DateTime>{
      for (final DateTime d in bookedDays) DateTime(d.year, d.month, d.day),
    };
    final DateTime start = DateTime(today.year, today.month, today.day);
    for (int i = 1; i <= 14; i++) {
      final DateTime d = DateTime(start.year, start.month, start.day + i);
      if (days.contains(d)) {
        return d;
      }
    }
    return null;
  }
}

/// Two live appointments of the same doctor whose times overlap, booked on different PCs while
/// offline (research R9).
class Clash {
  const Clash(this.a, this.b);

  final AppointmentEntity a;
  final AppointmentEntity b;
}

abstract class ClashFinder {
  static List<Clash> of(List<AppointmentEntity> day) {
    final List<AppointmentEntity> live = day
        .where((AppointmentEntity a) => a.status.isLive && a.startsMin != null && a.endsMin != null)
        .toList();
    final List<Clash> out = <Clash>[];
    for (int i = 0; i < live.length; i++) {
      for (int j = i + 1; j < live.length; j++) {
        final AppointmentEntity a = live[i];
        final AppointmentEntity b = live[j];
        if (a.doctorId == b.doctorId &&
            a.date == b.date &&
            a.deviceId != b.deviceId &&
            a.overlaps(b.startsMin!, b.endsMin!)) {
          out.add(Clash(a, b));
        }
      }
    }
    return out;
  }

  /// The ids of every appointment in a clash.
  static Set<String> ids(List<AppointmentEntity> day) => <String>{
    for (final Clash c in of(day)) ...<String>[c.a.id, c.b.id],
  };
}
