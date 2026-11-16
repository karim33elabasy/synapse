import 'package:synapse/core/licence/domain/entities/licence_state.dart';
import 'package:synapse/core/licence/domain/entities/licence_strip.dart';
import 'package:synapse/core/licence/domain/entities/licence_view.dart';
import 'package:synapse/core/licence/domain/offline_rule.dart';

/// Picks the one strip to show, by the priority in ui-contract §2.
abstract class LicenceStripRule {
  static const int endingSoonDays = 14;

  static LicenceStrip pick(LicenceView v, {required bool canManageClinic}) {
    if (v.state == LicenceState.suspended) {
      return const SuspendedStrip();
    }
    if (v.state == LicenceState.expired) {
      return ExpiredStrip(v.endsOn);
    }
    if (v.offlineReadOnly) {
      return OfflineReadOnlyStrip(v.offlineDays);
    }
    if (v.pendingStatus == LicenceState.suspended) {
      return const PendingSuspensionStrip();
    }
    if (v.pendingStatus == LicenceState.expired && canManageClinic) {
      return const PendingExpiryStrip();
    }
    if (OfflineRule.warn(v.offlineDays)) {
      return OfflineWarnStrip(v.offlineDays, OfflineRule.daysLeft(v.offlineDays));
    }
    if (v.state == LicenceState.grace && canManageClinic) {
      final DateTime? until = v.graceUntil;
      if (until != null) {
        return InGraceStrip(until);
      }
    }
    final int? left = v.daysLeft;
    if ((v.state == LicenceState.trial || v.state == LicenceState.active) &&
        canManageClinic &&
        left != null &&
        left <= endingSoonDays) {
      return EndingSoonStrip(left, isTrial: v.state == LicenceState.trial);
    }
    if (v.clockLooksWrong) {
      return const ClockWrongStrip();
    }
    return const NoStrip();
  }
}
