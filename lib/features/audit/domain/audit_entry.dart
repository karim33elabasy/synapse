import 'package:equatable/equatable.dart';

/// Which kind of action to show in the audit log.
enum AuditGroup { all, roles, approvals, money }

/// Action names (`audit_log.action`) that belong to each group.
abstract class AuditActions {
  static const List<String> roles = <String>[
    'role_created',
    'role_saved',
    'role_copied',
    'role_deleted',
    'member_role_reassigned',
    'role_changed',
    'role_money_changed',
  ];
  static const List<String> approvals = <String>[
    'approval_requested',
    'approval_decided',
    'approval_expired',
    'approval_pin_locked',
    'approval_policy_changed',
  ];
  static const List<String> money = <String>[
    'price_typed',
    'price_edited',
    'discount_given',
    'invoice_voided',
    'payment_refunded',
    'payment_method_changed',
    'money_settings_changed',
    'review_accepted',
    'review_reversed',
    'void_duplicate',
    'payment_destination_changed',
  ];

  static List<String>? of(AuditGroup g) {
    switch (g) {
      case AuditGroup.all:
        return null;
      case AuditGroup.roles:
        return roles;
      case AuditGroup.approvals:
        return approvals;
      case AuditGroup.money:
        return money;
    }
  }
}

/// One line of the audit log.
class AuditEntry extends Equatable {
  const AuditEntry({
    required this.id,
    required this.action,
    required this.at,
    this.memberName,
    this.entity,
    this.entityId,
    this.reason,
    this.added = const <String>[],
    this.removed = const <String>[],
    this.limitsBefore = const <String, Object?>{},
    this.limitsAfter = const <String, Object?>{},
    this.name,
    this.decision,
  });

  final String id;
  final String action;
  final DateTime at;
  final String? memberName;
  final String? entity;
  final String? entityId;
  final String? reason;

  /// Permission keys added / removed (`role_saved`).
  final List<String> added;
  final List<String> removed;
  final Map<String, Object?> limitsBefore;
  final Map<String, Object?> limitsAfter;

  /// Role name or other subject name carried in the diff, when there is one.
  final String? name;

  /// `approved` or `rejected` for `approval_decided`.
  final String? decision;

  bool get hasDetails =>
      added.isNotEmpty ||
      removed.isNotEmpty ||
      limitsBefore.isNotEmpty ||
      limitsAfter.isNotEmpty ||
      (reason ?? '').isNotEmpty;

  @override
  List<Object?> get props => <Object?>[
    id,
    action,
    at,
    memberName,
    entity,
    entityId,
    reason,
    added,
    removed,
    limitsBefore,
    limitsAfter,
    name,
    decision,
  ];
}

/// Filters for one page of the log.
class AuditFilter extends Equatable {
  const AuditFilter({
    this.group = AuditGroup.all,
    this.memberId,
    this.from,
    this.to,
    this.limit = 100,
  });

  final AuditGroup group;
  final String? memberId;
  final DateTime? from;
  final DateTime? to;
  final int limit;

  AuditFilter copyWith({
    AuditGroup? group,
    String? Function()? memberId,
    DateTime? Function()? from,
    DateTime? Function()? to,
    int? limit,
  }) => AuditFilter(
    group: group ?? this.group,
    memberId: memberId == null ? this.memberId : memberId(),
    from: from == null ? this.from : from(),
    to: to == null ? this.to : to(),
    limit: limit ?? this.limit,
  );

  @override
  List<Object?> get props => <Object?>[group, memberId, from, to, limit];
}
