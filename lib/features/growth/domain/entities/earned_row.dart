import 'package:equatable/equatable.dart';
import 'package:synapse/features/growth/domain/entities/earned_summary.dart';

/// What a money row counts through: the ad of the payer's first touch, or a flow's run (specs/019 R1).
class EarnedSource extends Equatable {
  const EarnedSource({
    required this.kind,
    required this.ref,
    required this.nameEn,
    required this.nameAr,
  });

  /// `ad` or `run`.
  final String kind;

  /// The ad's Meta id, or the flow's id.
  final String ref;
  final String nameEn;
  final String nameAr;

  bool get isAd => kind == 'ad';

  /// The name in the reader's language (an ad has one name).
  String name(String languageCode) => languageCode == 'ar' && nameAr.isNotEmpty ? nameAr : nameEn;

  @override
  List<Object?> get props => <Object?>[kind, ref, nameEn, nameAr];
}

/// One money row (payment, deposit or refund) and the part it counts in (specs/019 research R1–R4), with the other
/// reasons that also applied ("also followed by …"), which are listed and never added.
class EarnedRow extends Equatable {
  const EarnedRow({
    required this.paymentId,
    required this.contactId,
    required this.paidAt,
    required this.kind,
    required this.amountMinor,
    this.branchId,
    this.part,
    this.source,
    this.also = const <EarnedSource>[],
  });

  final String paymentId;
  final String contactId;

  /// The instant it was paid (UTC).
  final DateTime paidAt;

  /// `payment`, `deposit` or `refund`.
  final String kind;

  /// Negative for a refund.
  final int amountMinor;
  final String? branchId;

  /// Null when the row counts nowhere.
  final EarnedPart? part;
  final EarnedSource? source;

  /// Flows that also applied; empty when the row counts nowhere.
  final List<EarnedSource> also;

  bool get counted => part != null;

  @override
  List<Object?> get props => <Object?>[
    paymentId,
    contactId,
    paidAt,
    kind,
    amountMinor,
    branchId,
    part,
    source,
    also,
  ];
}

/// A person behind "Synapse earned you" for a period: their net per part and their counted rows (FR-016).
class EarnedPerson extends Equatable {
  const EarnedPerson({
    required this.contactId,
    required this.name,
    required this.parts,
    required this.rows,
    this.code,
  });

  final String contactId;
  final String? code;
  final String name;

  /// Net counted money per part (may be zero or negative after refunds).
  final Map<EarnedPart, int> parts;

  /// Counted payments and refunds, oldest first.
  final List<EarnedRow> rows;

  int get totalMinor => parts.values.fold(0, (int a, int b) => a + b);

  @override
  List<Object?> get props => <Object?>[contactId, code, name, parts, rows];
}
