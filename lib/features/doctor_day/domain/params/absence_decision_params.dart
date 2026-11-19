import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';

/// One choice for one affected row, as the cubit asks for it.
class DecideRowParams {
  const DecideRowParams({
    required this.member,
    required this.absence,
    required this.row,
    required this.choice,
    this.reasonText = '',
  });

  final CurrentMember? member;
  final AbsenceEntity absence;
  final AffectedRow row;
  final RowChoice choice;

  /// Written on a cancel and on a new time ("Doctor away – sick").
  final String reasonText;
}

/// One choice for many rows ("Same for all").
class DecideSameForAllParams {
  const DecideSameForAllParams({
    required this.member,
    required this.absence,
    required this.rows,
    required this.choice,
    this.reasonText = '',
  });

  final CurrentMember? member;
  final AbsenceEntity absence;
  final List<AffectedRow> rows;
  final RowChoice choice;
  final String reasonText;
}

/// "Change choice" on a decided row.
class UndoDecisionParams {
  const UndoDecisionParams({required this.member, required this.absence, required this.row});

  final CurrentMember? member;
  final AbsenceEntity absence;
  final AffectedRow row;
}

/// What the data source writes for a choice: the use case resolved the prices and the booking
/// settings of the doctor of the new place.
class DecisionWrite {
  const DecisionWrite({
    required this.params,
    this.settings,
    this.oldPriceMinor,
    this.newPriceMinor,
  });

  final DecideRowParams params;

  /// New time: the booking settings of the doctor of the new place.
  final BookingSettings? settings;
  final int? oldPriceMinor;
  final int? newPriceMinor;
}

/// What the data source writes for "Change choice": [settings] are the absent doctor's, to put a
/// moved booking back at its old time.
class UndoWrite {
  const UndoWrite({required this.params, this.settings});

  final UndoDecisionParams params;
  final BookingSettings? settings;
}
