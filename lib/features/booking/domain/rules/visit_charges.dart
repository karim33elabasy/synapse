import 'package:synapse/features/catalog/domain/entities/visit_charge_rule.dart';

/// The services a visit is charged automatically besides its opening service (review B item 2): the
/// specialty's rules, each replaced by the doctor's own rule for the same service (a doctor rule that is off
/// removes it). [offeredIds] (when given) drops a specialty rule for a service the doctor does not offer.
/// A free follow-up is charged nothing; [entryItemId] is never added twice.
abstract final class VisitCharges {
  static List<String> extras({
    required List<VisitChargeRule> rules,
    required String doctorId,
    required String? departmentId,
    required bool isFollowUp,
    required bool isFirstVisit,
    bool freeFollowUp = false,
    String? entryItemId,
    Set<String>? offeredIds,
  }) {
    if (freeFollowUp) {
      return const <String>[];
    }
    final Map<String, VisitChargeRule> byItem = <String, VisitChargeRule>{};
    for (final VisitChargeRule r in rules) {
      if (r.departmentId != null && r.departmentId == departmentId && r.isActive) {
        if (offeredIds == null || offeredIds.contains(r.itemId)) {
          byItem[r.itemId] = r;
        }
      }
    }
    for (final VisitChargeRule r in rules) {
      if (r.doctorId == doctorId) {
        if (r.isActive) {
          byItem[r.itemId] = r;
        } else {
          byItem.remove(r.itemId);
        }
      }
    }
    return <String>[
      for (final VisitChargeRule r in byItem.values)
        if (r.itemId != entryItemId &&
            switch (r.appliesOn) {
              AutoCharge.everyVisit => true,
              AutoCharge.newVisit => !isFollowUp,
              AutoCharge.firstVisit => isFirstVisit,
            })
          r.itemId,
    ];
  }

  /// The rule in force for [itemId] at the doctor's: the doctor's own (null `appliesOn` when switched off),
  /// else the specialty's; null when none.
  static ({AutoCharge? appliesOn, bool own})? ruleFor({
    required List<VisitChargeRule> rules,
    required String itemId,
    required String doctorId,
    required String? departmentId,
  }) {
    for (final VisitChargeRule r in rules) {
      if (r.doctorId == doctorId && r.itemId == itemId) {
        return (appliesOn: r.isActive ? r.appliesOn : null, own: true);
      }
    }
    for (final VisitChargeRule r in rules) {
      if (r.departmentId != null &&
          r.departmentId == departmentId &&
          r.itemId == itemId &&
          r.isActive) {
        return (appliesOn: r.appliesOn, own: false);
      }
    }
    return null;
  }
}
