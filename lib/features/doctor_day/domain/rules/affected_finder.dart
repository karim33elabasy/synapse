import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';

/// Which bookings an absence touches (specs/011 domain-contract `AffectedFinder.find`). Pure: the
/// data source hands it every candidate of the doctor in the dates and it keeps the right ones.
abstract final class AffectedFinder {
  static const Set<String> _ahead = <String>{'booked', 'confirmed'};

  /// The affected rows of [absence], here now first, then by date, time (or period start) and
  /// booking number.
  ///
  /// - A candidate belongs to the absence when its doctor or the doctor it covers for is absent, its
  ///   branch is covered ([doctorBranches] stands for "all branches"), its date is in the range,
  ///   and its time (or its period, from [periods] `id → (start, end)`) overlaps the window.
  /// - Booked and confirmed bookings are listed; on [today] also patients here now (waiting or
  ///   called). Walk-ins here now are listed whatever the window. Cancelled, done, no-show and
  ///   the patient in the room are not.
  /// - A booking is listed once, even when given twice.
  static List<AffectedRow> find({
    required AbsenceEntity absence,
    required List<AffectedRow> candidates,
    required String today,
    Map<String, (int, int)> periods = const <String, (int, int)>{},
    List<String> doctorBranches = const <String>[],
  }) {
    final Map<String, AffectedRow> out = <String, AffectedRow>{};
    for (final AffectedRow r in candidates) {
      if (out.containsKey(r.appointmentId) ||
          !_belongs(absence, r, today, periods, doctorBranches)) {
        continue;
      }
      out[r.appointmentId] = r;
    }
    return out.values.toList()
      ..sort((AffectedRow x, AffectedRow y) => compare(x, y, periods: periods));
  }

  static bool _belongs(
    AbsenceEntity a,
    AffectedRow r,
    String today,
    Map<String, (int, int)> periods,
    List<String> doctorBranches,
  ) {
    // The doctor seeing the patient, or the absent doctor a substitute covers for: the
    // substitute's own absence lists the bookings she covers (case "covered booking"), and the
    // covered doctor's absence keeps them.
    final bool hers = r.doctorId == a.doctorId || r.coveredForDoctorId == a.doctorId;
    if (!hers || !a.covers(r.branchId, doctorBranches: doctorBranches)) {
      return false;
    }
    if (r.date.compareTo(a.fromDate) < 0 || r.date.compareTo(a.toDate) > 0) {
      return false;
    }
    if (r.inRoom) {
      return false;
    }
    final bool here = r.date == today && r.hereNow;
    if (!here && !_ahead.contains(r.status)) {
      return false;
    }
    if (here && r.isWalkIn) {
      return true;
    }
    return _inWindow(a, r, periods);
  }

  static bool _inWindow(AbsenceEntity a, AffectedRow r, Map<String, (int, int)> periods) {
    if (!a.hasWindow) {
      return true;
    }
    int? from = r.startsMin;
    int? to = r.endsMin ?? (from == null ? null : from + 1);
    if (from == null && r.periodId != null) {
      final (int, int)? p = periods[r.periodId];
      if (p != null) {
        from = p.$1;
        to = p.$2 <= p.$1 ? 24 * 60 : p.$2;
      }
    }
    if (from == null) {
      // No time and no known period: the whole day is at stake.
      return true;
    }
    return from < a.toMin! && (to ?? from + 1) > a.fromMin!;
  }

  /// Here now first, then by date, by time or period start, by booking number.
  static int compare(
    AffectedRow x,
    AffectedRow y, {
    Map<String, (int, int)> periods = const <String, (int, int)>{},
  }) {
    if (x.hereNow != y.hereNow) {
      return x.hereNow ? -1 : 1;
    }
    final int byDate = x.date.compareTo(y.date);
    if (byDate != 0) {
      return byDate;
    }
    int at(AffectedRow r) => r.startsMin ?? periods[r.periodId]?.$1 ?? 24 * 60;
    final int byTime = at(x).compareTo(at(y));
    if (byTime != 0) {
      return byTime;
    }
    final int byNo = (x.bookingNo ?? 1 << 20).compareTo(y.bookingNo ?? 1 << 20);
    if (byNo != 0) {
      return byNo;
    }
    return (x.ticketNo ?? '').compareTo(y.ticketNo ?? '');
  }
}
