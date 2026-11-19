import 'package:equatable/equatable.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';

/// Why "Same for all" could not apply a choice to a row (specs/011 domain-contract).
enum NotFitReason {
  /// The substitute does not offer the booked service (or works elsewhere).
  substituteNoService,

  /// The substitute is away at that time too.
  substituteAway,

  /// No free place is left for a new time.
  noFreePlace,

  /// A new time or a cancel does not apply to a walk-in or a patient here now.
  notForWalkIn,

  /// "Send home" applies only to a patient here now.
  notHereNow,
}

/// What "Same for all" does: the rows it can decide, with each one's choice, and the others.
class SameForAllResult extends Equatable {
  const SameForAllResult({
    this.fits = const <(AffectedRow, RowChoice)>[],
    this.notFit = const <(AffectedRow, NotFitReason)>[],
  });

  final List<(AffectedRow, RowChoice)> fits;
  final List<(AffectedRow, NotFitReason)> notFit;

  @override
  List<Object?> get props => <Object?>[fits, notFit];
}

/// The saved choices of an absence (specs/011 R4, R8): which one is live, where a row stands, and
/// what one choice for many rows gives. Pure.
abstract final class DecisionPlan {
  /// The latest decision of one booking that no later decision reverses (a `keep` included); null
  /// when there is none.
  static AbsenceDecision? latest(List<AbsenceDecision> decisions) {
    final Set<String> reversed = <String>{
      for (final AbsenceDecision d in decisions)
        if (d.reversesId != null) d.reversesId!,
    };
    AbsenceDecision? out;
    for (final AbsenceDecision d in decisions) {
      if (reversed.contains(d.id)) {
        continue;
      }
      if (out == null || d.round > out.round || (d.round == out.round && _later(d, out))) {
        out = d;
      }
    }
    return out;
  }

  static bool _later(AbsenceDecision a, AbsenceDecision b) {
    final DateTime? x = a.decidedAt;
    final DateTime? y = b.decidedAt;
    if (x == null || y == null) {
      return a.id.compareTo(b.id) > 0;
    }
    return x.isAfter(y);
  }

  /// The live decision of one booking: the latest one not reversed, unless it is a `keep` (back to
  /// "needs a decision"); null when none.
  static AbsenceDecision? liveDecision(List<AbsenceDecision> decisions) {
    final AbsenceDecision? d = latest(decisions);
    return d == null || d.kind == AbsenceChoiceKind.keep ? null : d;
  }

  /// Where a row stands: the patient was told about the live decision, it is decided, or it needs a
  /// decision.
  static AffectedState rowState(AffectedRow row, AbsenceDecision? decision, {bool told = false}) {
    if (decision == null) {
      return AffectedState.needsDecision;
    }
    return told ? AffectedState.told : AffectedState.decided;
  }

  /// The affected list with its decisions: the rows [found] now, each with its live decision, plus
  /// the rows decided earlier that no longer match (moved to a new time or cancelled), shown at the
  /// place they had ([decided] holds their bookings as they are now). [told] are the bookings with
  /// a told call after their decision.
  static List<AffectedRow> attach({
    required List<AffectedRow> found,
    required List<AffectedRow> decided,
    required List<AbsenceDecision> decisions,
    Set<String> told = const <String>{},
  }) {
    final Map<String, List<AbsenceDecision>> by = <String, List<AbsenceDecision>>{};
    for (final AbsenceDecision d in decisions) {
      (by[d.appointmentId] ??= <AbsenceDecision>[]).add(d);
    }
    final List<AffectedRow> out = <AffectedRow>[];
    final Set<String> seen = <String>{};
    for (final AffectedRow r in found) {
      seen.add(r.appointmentId);
      final List<AbsenceDecision> mine = by[r.appointmentId] ?? const <AbsenceDecision>[];
      final AbsenceDecision? live = liveDecision(mine);
      out.add(
        r.copyWith(
          decision: live,
          clearDecision: live == null,
          oldTimeTaken: live == null && latest(mine)?.note == AbsenceDecision.oldTimeTaken,
          told: live != null && told.contains(r.appointmentId),
        ),
      );
    }
    for (final AffectedRow r in decided) {
      if (!seen.add(r.appointmentId)) {
        continue;
      }
      final List<AbsenceDecision> mine = by[r.appointmentId] ?? const <AbsenceDecision>[];
      final AbsenceDecision? live = liveDecision(mine);
      final AbsenceDecision? last = latest(mine);
      if (live == null && last?.note != AbsenceDecision.oldTimeTaken) {
        // Taken back and no longer affected (for example moved by hand): not listed.
        continue;
      }
      // The place it had when it was decided.
      final AbsenceDecision? first = mine.isEmpty
          ? null
          : mine.reduce((AbsenceDecision a, AbsenceDecision b) => a.round <= b.round ? a : b);
      out.add(
        r.copyWith(
          decision: live,
          clearDecision: live == null,
          oldTimeTaken: live == null,
          told: live != null && told.contains(r.appointmentId),
          date: first?.wasDate,
          startsMin: first?.wasStartsMin,
        ),
      );
    }
    return out;
  }

  /// One [choice] for many [rows] ("Same for all" on a selection or a day).
  ///
  /// - Substitute: the doctor must be among the row's options in [rankings] (by appointment id).
  /// - New time: the next free place in [places] that fits the row's branch, each place used once (a
  ///   period up to its places left); not for a walk-in or a patient here now.
  /// - Cancel: not for a walk-in or a patient here now. Send home: patients here now only.
  static SameForAllResult applySameForAll({
    required List<AffectedRow> rows,
    required RowChoice choice,
    Map<String, SubstituteRanking> rankings = const <String, SubstituteRanking>{},
    List<FreePlace> places = const <FreePlace>[],
  }) {
    final Map<FreePlace, int?> left = <FreePlace, int?>{
      for (final FreePlace p in places) p: p.isPeriod ? p.left : 1,
    };
    final List<(AffectedRow, RowChoice)> fits = <(AffectedRow, RowChoice)>[];
    final List<(AffectedRow, NotFitReason)> notFit = <(AffectedRow, NotFitReason)>[];
    for (final AffectedRow r in rows) {
      final bool here = r.hereNow || r.isWalkIn;
      switch (choice.kind) {
        case AbsenceChoiceKind.substitute:
          final String? doctor = choice.doctorId;
          final SubstituteRanking? ranking = rankings[r.appointmentId];
          if (doctor != null && ranking?.optionOf(doctor) != null) {
            fits.add((r, RowChoice.substitute(doctor)));
          } else if (doctor != null && ranking?.excluded[doctor] == SubstituteExclusion.absent) {
            notFit.add((r, NotFitReason.substituteAway));
          } else {
            notFit.add((r, NotFitReason.substituteNoService));
          }
        case AbsenceChoiceKind.newTime:
          if (here) {
            notFit.add((r, NotFitReason.notForWalkIn));
            continue;
          }
          final FreePlace? place = choice.place ?? _take(left, r.branchId);
          if (place == null) {
            notFit.add((r, NotFitReason.noFreePlace));
          } else {
            fits.add((
              r,
              RowChoice(kind: AbsenceChoiceKind.newTime, doctorId: choice.doctorId, place: place),
            ));
          }
        case AbsenceChoiceKind.cancel:
          if (here) {
            notFit.add((r, NotFitReason.notForWalkIn));
          } else {
            fits.add((r, const RowChoice.cancel()));
          }
        case AbsenceChoiceKind.sendHome:
          if (r.hereNow) {
            fits.add((r, const RowChoice.sendHome()));
          } else {
            notFit.add((r, NotFitReason.notHereNow));
          }
        case AbsenceChoiceKind.keep:
          break;
      }
    }
    return SameForAllResult(fits: fits, notFit: notFit);
  }

  static FreePlace? _take(Map<FreePlace, int?> left, String branchId) {
    for (final MapEntry<FreePlace, int?> e in left.entries) {
      if (!e.key.fits(branchId)) {
        continue;
      }
      final int? n = e.value;
      if (n == null || n > 0) {
        if (n != null) {
          left[e.key] = n - 1;
        }
        return e.key;
      }
    }
    return null;
  }
}
