import 'package:equatable/equatable.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/rules/merge_rule.dart';

/// What each side holds, so the desk sees what moves across.
class MergeCounts extends Equatable {
  const MergeCounts({this.visits = 0, this.invoices = 0, this.payments = 0, this.appointments = 0});

  final int visits;
  final int invoices;
  final int payments;
  final int appointments;

  @override
  List<Object?> get props => <Object?>[visits, invoices, payments, appointments];
}

/// Everything the merge dialog shows before the desk confirms.
class MergePreview extends Equatable {
  const MergePreview({
    required this.survivor,
    required this.merged,
    required this.fields,
    required this.blockers,
    required this.survivorCounts,
    required this.mergedCounts,
  });

  /// The older record; it stays.
  final PatientEntity survivor;
  final PatientEntity merged;

  /// Only the fields that differ.
  final List<MergeField> fields;
  final List<MergeBlocker> blockers;
  final MergeCounts survivorCounts;
  final MergeCounts mergedCounts;

  bool get canMerge => blockers.isEmpty;

  @override
  List<Object?> get props => <Object?>[
    survivor,
    merged,
    fields,
    blockers,
    survivorCounts,
    mergedCounts,
  ];
}
