import 'package:equatable/equatable.dart';
import 'package:synapse/features/catalog/domain/entities/preset_plan.dart';

/// What ticking or unticking a specialty did, for the message under the tiles.
class SpecialtyChange extends Equatable {
  const SpecialtyChange({
    this.servicesAdded = 0,
    this.diagnosesAdded = 0,
    this.turnedOn = 0,
    this.turnedOff = 0,
    this.usedKept = const <ExistingItem>[],
    this.keptForDoctors,
  });

  final int servicesAdded;
  final int diagnosesAdded;
  final int turnedOn;

  /// Unused items turned off.
  final int turnedOff;

  /// Used items: kept and turned off, each with how often it was used.
  final List<ExistingItem> usedKept;

  /// The department that stays on because doctors still work in it (null when it was turned off).
  final ExistingDepartment? keptForDoctors;

  @override
  List<Object?> get props => <Object?>[
    servicesAdded,
    diagnosesAdded,
    turnedOn,
    turnedOff,
    usedKept,
    keptForDoctors,
  ];
}
