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
/// Order: doctor, department, branch, institution, built-in default. Each key is resolved on its own.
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
    // Highest level wins, so index each key by level once, then walk the levels in order.
    final Map<PolicyKey, Map<PolicyLevel, PolicyRow>> byKey =
        <PolicyKey, Map<PolicyLevel, PolicyRow>>{};
    for (final PolicyRow r in rows) {
      if (r.deletedAt != null || !r.key.allowedAt(r.level)) {
        continue;
      }
      final bool applies = switch (r.level) {
        PolicyLevel.institution => true,
        PolicyLevel.branch => branchId != null && r.branchId == branchId,
        PolicyLevel.department => departmentId != null && r.departmentId == departmentId,
        PolicyLevel.doctor => r.doctorId == doctorId,
      };
      if (applies) {
        (byKey[r.key] ??= <PolicyLevel, PolicyRow>{})[r.level] = r;
      }
    }
    const List<PolicyLevel> order = <PolicyLevel>[
      PolicyLevel.doctor,
      PolicyLevel.department,
      PolicyLevel.branch,
      PolicyLevel.institution,
    ];
    final Map<PolicyKey, String> from = <PolicyKey, String>{};
    Object? pick(PolicyKey k) {
      final Map<PolicyLevel, PolicyRow>? levels = byKey[k];
      if (levels != null) {
        for (final PolicyLevel l in order) {
          final PolicyRow? r = levels[l];
          if (r != null) {
            from[k] = l.wire;
            return r.value;
          }
        }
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
      from: from,
    );
  }

  static int? _int(Object? v, int? fallback) => v is num ? v.toInt() : fallback;
}
