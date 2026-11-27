import 'dart:convert';

import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/core/approvals/domain/entities/approver.dart';
import 'package:synapse/core/auth/data/pin_state.dart';
import 'package:synapse/core/auth/domain/entities/role_limits.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/approvals_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clock_service.dart';

/// Reads and writes `approvals` on this PC.
class ApprovalsLocal {
  const ApprovalsLocal({required this.db, required this.clock});

  final AppDatabase db;
  final ClockService clock;

  static const String _select = 'SELECT * FROM ${Tables.approvals} WHERE deleted_at IS NULL';

  Future<String> insertPending({
    required ApprovalKind kind,
    required String entity,
    required String entityId,
    required String branchId,
    required String requestedBy,
    required String reason,
    required DateTime expiresOn,
    int? amountMinor,
    double? pct,
  }) => db.writeTransaction<String>(
    (DbTransaction tx) => tx.insert(Tables.approvals, <String, Object?>{
      ApprovalsCols.branchId: branchId,
      ApprovalsCols.kind: kind.value,
      ApprovalsCols.entity: entity,
      ApprovalsCols.entityId: entityId,
      ApprovalsCols.requestedBy: requestedBy,
      ApprovalsCols.amountMinor: amountMinor,
      ApprovalsCols.pct: pct,
      ApprovalsCols.reason: reason,
      ApprovalsCols.status: ApprovalStatus.pending.value,
      ApprovalsCols.expiresOn: _date(expiresOn),
    }),
  );

  Future<Approval?> get(String id) async {
    final DbRow? r = await db.getOptional('$_select AND id = ?', <Object?>[id]);
    return r == null ? null : _approval(r);
  }

  Future<void> decide({
    required String id,
    required bool approve,
    required String approverId,
    required String deviceId,
    String? rejectReason,
  }) => db.writeTransaction<void>((DbTransaction tx) async {
    if (!await _isPending(tx, id)) {
      return;
    }
    await tx.update(Tables.approvals, id, <String, Object?>{
      ApprovalsCols.status: (approve ? ApprovalStatus.approved : ApprovalStatus.rejected).value,
      ApprovalsCols.decidedBy: approverId,
      ApprovalsCols.decidedAt: clock.now().toUtc().toIso8601String(),
      ApprovalsCols.decidedDeviceId: deviceId,
      ApprovalsCols.rejectReason: approve ? null : rejectReason,
    });
  });

  /// Closes a request only while it is still pending, so a decision that synced in first wins.
  Future<void> close(String id, ApprovalStatus status) => db.writeTransaction<void>((
    DbTransaction tx,
  ) async {
    if (await _isPending(tx, id)) {
      await tx.update(Tables.approvals, id, <String, Object?>{ApprovalsCols.status: status.value});
    }
  });

  static Future<bool> _isPending(DbTransaction tx, String id) async =>
      (await tx.getOptional('SELECT status FROM ${Tables.approvals} WHERE id = ?', <Object?>[
        id,
      ]))?['status'] ==
      ApprovalStatus.pending.value;

  Stream<List<Approval>> watchPending() => db
      .watch(
        '$_select AND status = ? ORDER BY created_at',
        parameters: <Object?>[ApprovalStatus.pending.value],
      )
      .map((List<DbRow> rows) => rows.map(_approval).toList());

  Stream<List<Approval>> watchForEntity(String entity, String entityId) => db
      .watch(
        '$_select AND entity = ? AND entity_id = ? ORDER BY created_at DESC',
        parameters: <Object?>[entity, entityId],
      )
      .map((List<DbRow> rows) => rows.map(_approval).toList());

  // The approver's PIN hash is the copy this PC keeps for people who signed in on it
  // (member_sessions): the hash never syncs (review D item 9). [PinState] drops a copy reset on the
  // server. Someone who never signed in here approves from their own PC instead.
  static const String _approverSql =
      'SELECT m.id, m.display_name, s.pin_hash AS pin_hash, s.pin_set_at AS local_pin_set_at, '
      'm.pin_set_at AS server_pin_set_at, r.permissions, r.limits '
      'FROM ${Tables.members} m JOIN ${Tables.roles} r ON r.id = m.role_id '
      'LEFT JOIN ${Tables.memberSessions} s ON s.id = m.id '
      'WHERE m.is_active = 1 AND r.deleted_at IS NULL AND COALESCE(m.is_system, 0) = 0';

  Future<Approver?> approver(String memberId) async {
    final DbRow? r = await db.getOptional('$_approverSql AND m.id = ?', <Object?>[memberId]);
    return r == null ? null : _approver(r);
  }

  /// Active members whose role carries `admin.approve_requests`.
  Future<List<Approver>> approvers() async {
    final List<DbRow> rows = await db.getAll(
      '$_approverSql ORDER BY m.display_name COLLATE NOCASE',
    );
    return rows
        .map(_approver)
        .where((Approver a) => a.permissions.contains('admin.approve_requests'))
        .toList();
  }

  static Object? _json(Object? raw) {
    if (raw is String && raw.isNotEmpty) {
      try {
        return jsonDecode(raw);
      } on FormatException {
        return null;
      }
    }
    return raw;
  }

  static Approver _approver(DbRow r) {
    final Object? perms = _json(r['permissions']);
    final Object? limits = _json(r['limits']);
    return Approver(
      id: r['id']! as String,
      name: (r['display_name'] ?? '') as String,
      pinHash: PinState.resolve(
        localHash: r['pin_hash'] as String?,
        localSetAt: r['local_pin_set_at'] as String?,
        serverSetAt: r['server_pin_set_at'] as String?,
        synced: true,
      ).hash,
      permissions: perms is Map
          ? <String>{
              for (final MapEntry<dynamic, dynamic> e in perms.entries)
                if (e.value == true) e.key as String,
            }
          : perms is List
          ? perms.whereType<String>().toSet()
          : <String>{},
      limits: RoleLimits.fromJson(limits is Map ? Map<String, dynamic>.from(limits) : null),
    );
  }

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime? _time(Object? v) => v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;

  static Approval _approval(DbRow r) => Approval(
    id: r[CommonCols.id]! as String,
    branchId: (r[ApprovalsCols.branchId] ?? '') as String,
    kind: ApprovalKind.of(r[ApprovalsCols.kind] as String?) ?? ApprovalKind.discount,
    entity: (r[ApprovalsCols.entity] ?? '') as String,
    entityId: (r[ApprovalsCols.entityId] ?? '') as String,
    requestedBy: (r[ApprovalsCols.requestedBy] ?? '') as String,
    reason: (r[ApprovalsCols.reason] ?? '') as String,
    status: ApprovalStatus.of(r[ApprovalsCols.status] as String?),
    expiresOn: _time(r[ApprovalsCols.expiresOn]) ?? DateTime.fromMillisecondsSinceEpoch(0),
    createdAt: _time(r[CommonCols.createdAt]) ?? DateTime.fromMillisecondsSinceEpoch(0),
    amountMinor: (r[ApprovalsCols.amountMinor] as num?)?.toInt(),
    pct: (r[ApprovalsCols.pct] as num?)?.toDouble(),
    decidedBy: r[ApprovalsCols.decidedBy] as String?,
    decidedAt: _time(r[ApprovalsCols.decidedAt]),
    decidedDeviceId: r[ApprovalsCols.decidedDeviceId] as String?,
    rejectReason: r[ApprovalsCols.rejectReason] as String?,
  );
}
