import 'package:synapse/core/licence/domain/entities/licence_strip.dart';
import 'package:synapse/core/licence/domain/entities/licence_view.dart';

/// Who is reminded that the licence is ending, and when (FR-014): a member who can manage the
/// clinic, once per clinic day, while the licence is ending soon or in its grace days.
abstract class ReminderRule {
  static bool due(
    LicenceView view, {
    required bool canManageClinic,
    required DateTime? lastReminded,
    required DateTime today,
  }) {
    if (!canManageClinic) {
      return false;
    }
    final bool ending = view.strip is EndingSoonStrip || view.strip is InGraceStrip;
    if (!ending) {
      return false;
    }
    if (lastReminded == null) {
      return true;
    }
    final DateTime a = DateTime.utc(lastReminded.year, lastReminded.month, lastReminded.day);
    final DateTime b = DateTime.utc(today.year, today.month, today.day);
    return a != b;
  }

  /// The last day the member can still work normally: the end of the licence, or of its grace.
  static DateTime? until(LicenceView view) =>
      view.strip is InGraceStrip ? view.graceUntil : view.endsOn;
}
