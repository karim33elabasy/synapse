import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';

/// One stored policy row (a `booking_policy_settings` row), as the resolver needs it.
class PolicyRow {
  const PolicyRow({
    required this.level,
    required this.key,
    required this.value,
    this.branchId,
    this.departmentId,
    this.doctorId,
    this.deletedAt,
    this.id,
  });

  /// The stored row id (needed to pick rows for apply-down). Null for in-memory rows.
  final String? id;
  final PolicyLevel level;
  final String? branchId;
  final String? departmentId;
  final String? doctorId;
  final PolicyKey key;

  /// The unwrapped value (the `v` inside `{"v": ..}`). May be null (for example "no limit").
  final Object? value;
  final DateTime? deletedAt;
}

/// Works out which policy applies to one doctor at one branch.
///
/// Order: the doctor (this branch, then every branch), the specialty (this branch, then every branch), the
/// branch, the institution, the built-in default. Each key is resolved on its own.
///
/// [clinicPolicy] is the clinic's old `settings.booking.mode` (before slice 010). It only stands in
/// for the institution's `policy` when no level stores one, so a clinic set to "walk-in only" the
/// old way still books that way; it reports as coming from the institution.
class PolicyResolver {
  const PolicyResolver();

  BookingSettings resolve({
    required List<PolicyRow> rows,
    required String? branchId,
    required String doctorId,
    required String? departmentId,
    BookingPolicy? clinicPolicy,
  }) {
    // The most specific row wins: a doctor's value for this branch, the doctor's for every branch, the
    // specialty's for this branch, the specialty's, the branch's, the clinic's.
    final Map<PolicyKey, (int, PolicyRow)> best = <PolicyKey, (int, PolicyRow)>{};
    for (final PolicyRow r in rows) {
      if (r.deletedAt != null || !r.key.allowedAt(r.level)) {
        continue;
      }
      final bool sameBranch = branchId != null && r.branchId == branchId;
      final int? rank = switch (r.level) {
        PolicyLevel.doctor when r.doctorId == doctorId =>
          r.branchId == null ? 2 : (sameBranch ? 1 : null),
        PolicyLevel.department when departmentId != null && r.departmentId == departmentId =>
          r.branchId == null ? 4 : (sameBranch ? 3 : null),
        PolicyLevel.branch when sameBranch => 5,
        PolicyLevel.institution => 6,
        _ => null,
      };
      if (rank == null) {
        continue;
      }
      final (int, PolicyRow)? had = best[r.key];
      if (had == null || rank < had.$1) {
        best[r.key] = (rank, r);
      }
    }
    final Map<PolicyKey, String> from = <PolicyKey, String>{};
    Object? pick(PolicyKey k) {
      final (int, PolicyRow)? hit = best[k];
      if (hit != null) {
        from[k] = hit.$2.level.wire;
        return hit.$2.value;
      }
      if (k == PolicyKey.policy && clinicPolicy != null) {
        from[k] = PolicyLevel.institution.wire;
        return clinicPolicy.wire;
      }
      from[k] = 'default';
      return k.defaultValue;
    }

    final BookingPolicy policy = BookingPolicy.fromWire(pick(PolicyKey.policy));
    return BookingSettings(
      policy: policy,
      defaultMinutes: _int(pick(PolicyKey.slotMinutes), 30)!,
      maxPerPeriod: _int(pick(PolicyKey.periodMax), null),
      allowOver: pick(PolicyKey.allowOver) == true,
      overMax: _int(pick(PolicyKey.overMax), 3)!,
      lateAfterMin: _int(pick(PolicyKey.lateAfterMin), 15)!,
      followUpDays: _int(pick(PolicyKey.followUpDays), 14)!,
      queueRule: QueueRule.fromValue(pick(PolicyKey.queueRule)),
      walkInsBetween: pick(PolicyKey.walkInsBetween) != false,
      workMode: pick(PolicyKey.workMode)?.toString() ?? 'reception_all',
      waitLimitMin: _int(pick(PolicyKey.waitLimitMin), 30)!,
      estimateTimes: pick(PolicyKey.estimateTimes) == true,
      walkInCutoffMin: _int(pick(PolicyKey.walkInCutoffMin), 0)!,
      confirmBookings: ConfirmBookings.fromWire(pick(PolicyKey.confirmBookings)),
      attendanceCheck: pick(PolicyKey.attendanceCheck) == true,
      online: <PolicyKey, Object?>{for (final PolicyKey k in PolicyKey.online) k: pick(k)},
      from: from,
    );
  }

  static int? _int(Object? v, int? fallback) => v is num ? v.toInt() : fallback;
}
