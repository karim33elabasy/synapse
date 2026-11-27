import 'package:equatable/equatable.dart';

/// When a service is charged automatically as a visit opens (phase 2, review B item 2).
enum AutoCharge {
  /// Every visit with the doctor.
  everyVisit('every_visit'),

  /// New visits only (not a follow-up).
  newVisit('new_visit'),

  /// Only the patient's first visit in the specialty (opening a file).
  firstVisit('first_visit');

  const AutoCharge(this.wire);
  final String wire;

  static AutoCharge? fromWire(Object? v) {
    for (final AutoCharge a in values) {
      if (a.wire == v) {
        return a;
      }
    }
    return null;
  }
}

/// One service a specialty's (or a doctor's) visits are charged automatically. A doctor row with [isActive]
/// false switches the specialty's rule off for that doctor. The price is never here: the usual resolver
/// (doctor → branch → clinic price) prices it.
class VisitChargeRule extends Equatable {
  const VisitChargeRule({
    required this.id,
    required this.itemId,
    required this.appliesOn,
    this.departmentId,
    this.doctorId,
    this.isActive = true,
  });

  final String id;
  final String? departmentId;
  final String? doctorId;
  final String itemId;
  final AutoCharge appliesOn;
  final bool isActive;

  @override
  List<Object?> get props => <Object?>[id, departmentId, doctorId, itemId, appliesOn, isActive];
}
