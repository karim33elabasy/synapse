import 'package:equatable/equatable.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';

/// A late start and/or an early end of one doctor's day at one branch (specs/011 US4). Minutes
/// are clock minutes of that day; [shiftStarts]–[shiftEnds] are his scheduled hours that day.
class ShiftChange extends Equatable {
  const ShiftChange({
    required this.doctorId,
    required this.branchId,
    required this.date,
    required this.shiftStarts,
    required this.shiftEnds,
    this.startMin,
    this.endsMin,
    this.savedStart,
    this.savedEnd,
    this.note = '',
  });

  final String doctorId;
  final String branchId;

  /// `yyyy-MM-dd`.
  final String date;

  /// The doctor's SCHEDULED hours that day (never the already-changed day, review B item 4).
  final int shiftStarts;
  final int shiftEnds;

  /// The new start (late); null: on time.
  final int? startMin;

  /// The new end (leaving early); null: as scheduled.
  final int? endsMin;

  /// What is saved for the day now (null: as scheduled); a save must change something.
  final int? savedStart;
  final int? savedEnd;

  /// The reason, required (specs/011 FR-005).
  final String note;

  /// Why the change cannot be saved yet; null when it can.
  ShiftProblem? get problem {
    final int? s = startMin;
    final int? e = endsMin;
    if (s != null && (s < shiftStarts || s >= shiftEnds)) {
      return ShiftProblem.badStart;
    }
    if (e != null && (e <= (s ?? shiftStarts) || e > shiftEnds)) {
      return ShiftProblem.badEnd;
    }
    if (_norm(s, shiftStarts) == _norm(savedStart, shiftStarts) &&
        _norm(e, shiftEnds) == _norm(savedEnd, shiftEnds)) {
      return ShiftProblem.nothing;
    }
    if (note.trim().isEmpty) {
      return ShiftProblem.noReason;
    }
    return null;
  }

  /// The start, or null when it is the scheduled one ("on time").
  int? get effectiveStart => _norm(startMin, shiftStarts);

  /// The end, or null when it is the scheduled one.
  int? get effectiveEnd => _norm(endsMin, shiftEnds);

  static int? _norm(int? v, int scheduled) => v == null || v == scheduled ? null : v;

  /// Inside the scheduled hours, the start before the end, different from what is saved, with a
  /// reason. Going back to the scheduled hours (both null) is a valid change.
  bool get isValid => problem == null;

  @override
  List<Object?> get props => <Object?>[
    doctorId,
    branchId,
    date,
    shiftStarts,
    shiftEnds,
    startMin,
    endsMin,
    savedStart,
    savedEnd,
    note,
  ];
}

/// Why a shift change cannot be saved yet.
enum ShiftProblem { badStart, badEnd, nothing, noReason }

/// Who a shift change touches, before it is saved: nothing moves by itself (specs/011 FR-011).
class ShiftPreview extends Equatable {
  const ShiftPreview({
    this.listed = const <AffectedRow>[],
    this.startsLater = const <AffectedRow>[],
    this.moved = const <(AffectedRow, int)>[],
    this.waiting = const <AffectedRow>[],
  });

  /// Fixed-time bookings that move later, in order, with their new start (phase 2: shown before saving).
  final List<(AffectedRow, int)> moved;

  /// Patients already waiting today: never moved, listed so reception can tell them.
  final List<AffectedRow> waiting;

  /// Bookings outside the new hours: reception decides for each after saving.
  final List<AffectedRow> listed;

  /// Period and booking-order patients told "starts at …" (no decision).
  final List<AffectedRow> startsLater;

  @override
  List<Object?> get props => <Object?>[listed, startsLater, moved, waiting];
}

/// What a saved shift change did.
class ShiftSaved extends Equatable {
  const ShiftSaved({required this.shiftId, this.moved = 0, this.listed = 0, this.startsLater = 0});

  /// The shift record: its screen lists the bookings that need a decision.
  final String shiftId;
  final int moved;
  final int listed;
  final int startsLater;

  @override
  List<Object?> get props => <Object?>[shiftId, moved, listed, startsLater];
}
