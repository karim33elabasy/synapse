import 'package:equatable/equatable.dart';
import 'package:synapse/features/growth/domain/entities/earned_summary.dart';

/// One money row (payment, deposit or refund) and the part it counts in (specs/019 research R1–R4), with the other
/// reasons that also applied ("also followed by …"), which are listed and never added.
class EarnedRow extends Equatable {
  const EarnedRow({
    required this.paymentId,
    required this.contactId,
    required this.paidAt,
    required this.amountMinor,
    this.part,
    this.sourceKind,
    this.sourceId,
    this.sourceLabel,
    this.also = const <String>[],
  });

  final String paymentId;
  final String contactId;
  final DateTime paidAt;
  final int amountMinor;

  /// Null when the row counts nowhere.
  final EarnedPart? part;

  /// `ad` or `run`.
  final String? sourceKind;
  final String? sourceId;

  /// The ad's or the flow's name.
  final String? sourceLabel;
  final List<String> also;

  @override
  List<Object?> get props => <Object?>[
    paymentId,
    contactId,
    paidAt,
    amountMinor,
    part,
    sourceKind,
    sourceId,
    also,
  ];
}
