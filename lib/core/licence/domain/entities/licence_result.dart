import 'package:equatable/equatable.dart';
import 'package:synapse/core/licence/domain/entities/licence_state.dart';

/// What the rule says about one clinic day (the twin of `public.licence_state`).
class LicenceResult extends Equatable {
  const LicenceResult({
    required this.state,
    required this.endsOn,
    required this.graceUntil,
    required this.daysLeft,
    required this.canWrite,
    required this.canPrint,
    required this.canExport,
    required this.pendingStatus,
    required this.hasRow,
  });

  /// A clinic with no licence row works as Active (FR-004).
  const LicenceResult.noRow()
    : state = LicenceState.active,
      endsOn = null,
      graceUntil = null,
      daysLeft = null,
      canWrite = true,
      canPrint = true,
      canExport = true,
      pendingStatus = null,
      hasRow = false;

  final LicenceState state;
  final DateTime? endsOn;
  final DateTime? graceUntil;
  final int? daysLeft;
  final bool canWrite;
  final bool canPrint;
  final bool canExport;

  /// `suspended` or `expired` when a different row of that status counts from tomorrow.
  final LicenceState? pendingStatus;
  final bool hasRow;

  @override
  List<Object?> get props => <Object?>[
    state,
    endsOn,
    graceUntil,
    daysLeft,
    canWrite,
    canPrint,
    canExport,
    pendingStatus,
    hasRow,
  ];
}
