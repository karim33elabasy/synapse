import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/booking/domain/rules/booking_numbers.dart';
import 'package:synapse/features/conflicts/domain/booking_conflict.dart';

/// A doctor period, reduced to what conflict detection needs.
class PeriodLite {
  const PeriodLite({
    required this.id,
    required this.doctorId,
    required this.branchId,
    this.max,
    this.deletedAt,
  });

  final String id;
  final String doctorId;
  final String branchId;

  /// The period's own limit; null falls back to the policy's `period_max`.
  final int? max;
  final DateTime? deletedAt;
}

/// Stable id for a conflict. The same inputs give the same id on every device
/// and on the server (`_uuid_v5(org || kind || doctor || branch || date || ids)`).
String conflictId(
  String orgId,
  ConflictKind kind,
  String doctorId,
  String branchId,
  String date,
  List<String> apptIds,
) {
  final sorted = List<String>.of(apptIds)..sort();
  return DeterministicId.global('$orgId${kind.wire}$doctorId$branchId$date${sorted.join(',')}');
}

/// Finds every conflict among [appts]. Cancelled, no-show and deleted
/// bookings are ignored. Groups are by (doctor, branch, date), where the doctor is the one the
/// booking belongs to: a booking a substitute covers stays in the absent doctor's group (specs/011
/// R5), as `_booking_conflicts_found` on the server.
List<BookingConflict> detect({
  required String orgId,
  required List<ApptLite> appts,
  required List<PeriodLite> periods,
  required BookingSettings settings,
}) {
  final live = <String, PeriodLite>{
    for (final p in periods)
      if (p.deletedAt == null) p.id: p,
  };
  final groups = <String, List<ApptLite>>{};
  for (final a in appts) {
    if (!a.isActive) continue;
    groups.putIfAbsent('${a.ownerDoctorId}|${a.branchId}|${a.date}', () => []).add(a);
  }
  final out = <BookingConflict>[];
  for (final g in groups.values) {
    final first = g.first;
    BookingConflict make(
      ConflictKind kind,
      List<ApptLite> items, {
      String? periodId,
      Map<String, Object?> detail = const {},
    }) {
      final ids = items.map((e) => e.id).toList()..sort();
      return BookingConflict(
        id: conflictId(orgId, kind, first.ownerDoctorId, first.branchId, first.date, ids),
        kind: kind,
        doctorId: first.ownerDoctorId,
        branchId: first.branchId,
        date: first.date,
        periodId: periodId,
        appointmentIds: ids,
        detail: detail,
      );
    }

    out
      ..addAll(_timeClashes(g).map((c) => make(ConflictKind.timeClash, c)))
      ..addAll(_sameNumbers(g, make))
      ..addAll(_overLimits(g, live, settings, make))
      ..addAll(_patientTwice(g).map((c) => make(ConflictKind.patientTwice, c)))
      ..addAll(_periodsGone(g, live, make));
  }
  return out;
}

List<List<ApptLite>> _timeClashes(List<ApptLite> g) {
  final timed = g.where((a) => !a.isExtra && a.startAt != null && a.endAt != null).toList()
    ..sort((a, b) => a.startAt!.compareTo(b.startAt!));
  final clusters = <List<ApptLite>>[];
  List<ApptLite>? cur;
  DateTime? curEnd;
  for (final a in timed) {
    if (cur != null && a.startAt!.isBefore(curEnd!)) {
      cur.add(a);
      if (a.endAt!.isAfter(curEnd)) curEnd = a.endAt;
    } else {
      cur = [a];
      curEnd = a.endAt;
      clusters.add(cur);
    }
  }
  return clusters.where((c) => c.length > 1).toList();
}

Iterable<BookingConflict> _sameNumbers(
  List<ApptLite> g,
  BookingConflict Function(
    ConflictKind,
    List<ApptLite>, {
    String? periodId,
    Map<String, Object?> detail,
  })
  make,
) sync* {
  final by = <String, List<ApptLite>>{};
  for (final a in g) {
    if (a.bookingMode != 'booking_order' || a.bookingNo == null || a.periodId == null) {
      continue;
    }
    by.putIfAbsent('${a.periodId}|${a.bookingNo}', () => []).add(a);
  }
  for (final items in by.values) {
    if (items.length < 2) continue;
    yield make(
      ConflictKind.sameNumber,
      items,
      periodId: items.first.periodId,
      detail: {'booking_no': items.first.bookingNo},
    );
  }
}

Iterable<BookingConflict> _overLimits(
  List<ApptLite> g,
  Map<String, PeriodLite> live,
  BookingSettings settings,
  BookingConflict Function(
    ConflictKind,
    List<ApptLite>, {
    String? periodId,
    Map<String, Object?> detail,
  })
  make,
) sync* {
  final by = <String, List<ApptLite>>{};
  for (final a in g) {
    if (a.isExtra || a.periodId == null) continue;
    if (a.bookingMode != 'period' && a.bookingMode != 'booking_order') continue;
    by.putIfAbsent(a.periodId!, () => []).add(a);
  }
  for (final e in by.entries) {
    final max = live[e.key]?.max ?? settings.periodMax;
    if (max == null || e.value.length <= max) continue;
    yield make(
      ConflictKind.overLimit,
      e.value,
      periodId: e.key,
      detail: {'count': e.value.length, 'max': max},
    );
  }
}

Iterable<List<ApptLite>> _patientTwice(List<ApptLite> g) {
  final by = <String, List<ApptLite>>{};
  for (final a in g) {
    if (a.contactId == null) continue;
    by.putIfAbsent(a.contactId!, () => []).add(a);
  }
  return by.values.where((v) => v.length > 1);
}

Iterable<BookingConflict> _periodsGone(
  List<ApptLite> g,
  Map<String, PeriodLite> live,
  BookingConflict Function(
    ConflictKind,
    List<ApptLite>, {
    String? periodId,
    Map<String, Object?> detail,
  })
  make,
) sync* {
  final by = <String, List<ApptLite>>{};
  for (final a in g) {
    final p = a.periodId;
    if (p == null || live.containsKey(p)) continue;
    by.putIfAbsent(p, () => []).add(a);
  }
  for (final e in by.entries) {
    yield make(ConflictKind.periodGone, e.value, periodId: e.key);
  }
}
