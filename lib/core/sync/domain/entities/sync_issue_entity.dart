import 'package:equatable/equatable.dart';

/// One change the clinic could not accept, kept on this PC ("Needs attention").
/// Presentation never sees the raw change.
class SyncIssueEntity extends Equatable {
  const SyncIssueEntity({
    required this.id,
    required this.kind,
    required this.reasonCode,
    required this.madeAt,
    required this.attempts,
    this.patientCode,
    this.patientName,
    this.memberId,
    this.memberName,
    this.serverCode,
  });

  final String id;

  /// `contact_new`, `contact_change`, `event`, `audit` or `other`.
  final String kind;

  /// One of the reason codes in `SyncReasons`; each has its own words.
  final String reasonCode;
  final String? serverCode;
  final DateTime? madeAt;
  final int attempts;

  /// What it is about, kept on this PC only.
  final String? patientCode;
  final String? patientName;
  final String? memberId;
  final String? memberName;

  bool get isNewPatient => kind == 'contact_new';

  @override
  List<Object?> get props => <Object?>[
    id,
    kind,
    reasonCode,
    serverCode,
    madeAt,
    attempts,
    patientCode,
    patientName,
    memberId,
    memberName,
  ];
}
