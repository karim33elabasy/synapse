import 'package:equatable/equatable.dart';

/// A lead folded into a patient that reception can still undo (`lead_folds_of`).
class LeadFold extends Equatable {
  const LeadFold({
    required this.mergeId,
    required this.leadId,
    required this.leadName,
    required this.automatic,
    required this.mergedAt,
  });

  final String mergeId;
  final String leadId;
  final String leadName;

  /// Folded by the system (the phone and name matched), not chosen at the desk.
  final bool automatic;
  final DateTime? mergedAt;

  @override
  List<Object?> get props => <Object?>[mergeId, leadId, leadName, automatic, mergedAt];
}
