import 'package:equatable/equatable.dart';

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
    this.note = '',
  });

  final String doctorId;
  final String branchId;

  /// `yyyy-MM-dd`.
  final String date;
  final int shiftStarts;
  final int shiftEnds;

  /// The new start (late); null: on time.
  final int? startMin;

  /// The new end (leaving early); null: as scheduled.
  final int? endsMin;
  final String note;

  /// Late or leaving early, inside the scheduled hours, and the start before the end.
  bool get isValid {
    final int s = startMin ?? shiftStarts;
    final int e = endsMin ?? shiftEnds;
    return (startMin != null || endsMin != null) &&
        (startMin == null || (startMin! > shiftStarts && startMin! < shiftEnds)) &&
        (endsMin == null || (endsMin! < shiftEnds && endsMin! > shiftStarts)) &&
        s < e;
  }

  @override
  List<Object?> get props => <Object?>[
    doctorId,
    branchId,
    date,
    shiftStarts,
    shiftEnds,
    startMin,
    endsMin,
    note,
  ];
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
