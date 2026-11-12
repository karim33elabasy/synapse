import 'package:equatable/equatable.dart';

/// Setting a refused change aside: who does it and why (the reason is kept in the audit log,
/// so it is not part of equality or logs).
class DiscardIssueParams extends Equatable {
  const DiscardIssueParams({required this.issueId, required this.reason});

  final String issueId;
  final String reason;

  @override
  List<Object?> get props => <Object?>[issueId];
}

class DiscardIssueRequest extends Equatable {
  const DiscardIssueRequest({required this.memberId, required this.params});

  final String memberId;
  final DiscardIssueParams params;

  @override
  List<Object?> get props => <Object?>[memberId, params];
}
