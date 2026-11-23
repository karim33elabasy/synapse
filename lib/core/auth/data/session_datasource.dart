import 'dart:convert';

import 'package:synapse/core/auth/data/member_model.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/domain/entities/role_limits.dart';
import 'package:synapse/core/auth/domain/entities/signed_in_member_entity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/member_sessions_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clock_service.dart';

/// A signed-in member as this PC sees them: the stored session row, overridden by the synced
/// `members` and `roles` rows once those exist.
class SessionRow {
  const SessionRow({
    required this.memberId,
    required this.displayName,
    required this.signInName,
    required this.roleKey,
    required this.permissions,
    required this.pinHash,
    required this.failedPinAttempts,
    required this.pinBlocked,
    required this.needsPasswordChange,
    this.limits = const RoleLimits(),
    this.sessionEnded = false,
  });

  final String memberId;
  final String displayName;
  final String signInName;
  final RoleKey roleKey;
  final Set<Permission> permissions;
  final RoleLimits limits;
  final String? pinHash;
  final int failedPinAttempts;
  final bool pinBlocked;
  final bool needsPasswordChange;

  /// The server ended this member's saved sign-in: the password is needed once.
  final bool sessionEnded;

  bool get hasPin => pinHash != null && pinHash!.isNotEmpty;

  SignedInMemberEntity toEntity() => SignedInMemberEntity(
    memberId: memberId,
    displayName: displayName,
    pinBlocked: pinBlocked,
    failedPinAttempts: failedPinAttempts,
    needsPasswordChange: needsPasswordChange,
    hasPin: hasPin,
    roleKey: roleKey,
    sessionEnded: sessionEnded,
  );

  CurrentMember toCurrent() => CurrentMember(
    memberId: memberId,
    displayName: displayName,
    roleKey: roleKey,
    permissions: permissions,
    limits: limits,
  );
}

/// The PC's record of who is signed in (`member_sessions`).
abstract class MainSessionDatasource {
  /// The device id of this PC, or null when it is not registered yet.
  Future<String?> registeredDeviceId();

  /// Records that [member] signed in here: a fresh row with no failed PINs and no block. The
  /// hidden "Synapse team" member is never recorded (specs/016 US7): its session lives in memory.
  Future<void> recordSignIn(MemberModel member);

  Future<void> removeSignIn(String memberId);

  /// Live list, most recently unlocked first. Members whose synced account is disabled are
  /// left out.
  Stream<List<SessionRow>> watchSessions();

  Future<SessionRow?> read(String memberId);

  /// Ids of signed-in members whose synced account is now disabled.
  Future<List<String>> inactiveMemberIds();

  /// Members saved on this PC who do not belong to the clinic [orgId] (another clinic, or a deleted one).
  Future<List<String>> otherClinicMemberIds(String orgId);

  Future<void> recordFailedAttempt(String memberId, {required int failed, required bool blocked});

  Future<void> recordUnlock(String memberId);

  /// Stores the new PIN hash and clears the failure count and the block.
  Future<void> storePinHash(String memberId, String pinHash);

  Future<void> clearNeedsPasswordChange(String memberId);

  /// Ids of everyone saved on this PC (any clinic), for checking their saved sign-ins.
  Future<List<String>> savedMemberIds();

  /// Marks that the server ended [memberId]'s saved sign-in: the PIN no longer opens the app until
  /// they sign in with their password. A new sign-in writes a fresh row and clears it.
  Future<void> markSessionEnded(String memberId);

  /// Changes of [memberId] that have not reached the server: queued uploads that name them
  /// plus parked ("Needs attention") changes still open.
  Future<int> waitingChangesOf(String memberId);
}

class LocalSessionDatasource implements MainSessionDatasource {
  const LocalSessionDatasource({required this.db, required this.clock});

  final AppDatabase db;
  final ClockService clock;

  // The stored row, overridden by the synced member and role when they exist (a PIN changed
  // on another PC, a role changed, an account disabled). A synced PIN of NULL means "reset".
  static const String _select = '''
SELECT s.id AS member_id,
  s.display_name AS display_name,
  s.sign_in_name AS sign_in_name,
  CASE WHEN r.id IS NOT NULL THEN r.key ELSE s.role_key END AS role_key,
  CASE WHEN r.id IS NOT NULL THEN r.permissions ELSE s.permissions END AS permissions,
  r.limits AS limits,
  CASE WHEN m.id IS NOT NULL THEN m.pin_hash ELSE s.pin_hash END AS pin_hash,
  s.failed_pin_attempts AS failed_pin_attempts,
  s.pin_blocked AS pin_blocked,
  s.needs_password_change AS needs_password_change,
  s.session_ended AS session_ended,
  CASE WHEN m.id IS NOT NULL THEN m.is_active ELSE 1 END AS is_active,
  s.last_unlock_at AS last_unlock_at
FROM member_sessions s
LEFT JOIN members m ON m.id = s.id
LEFT JOIN roles r ON r.id = m.role_id
''';

  /// Only the people of the clinic this PC is registered to: those saved with its clinic id, and those
  /// saved before the clinic was recorded whose account is in this PC's synced staff list. Every branch
  /// of the clinic shares one list, so a member who works in several branches keeps their quick sign-in.
  /// A PC that is not registered yet shows everyone saved on it.
  static const String _thisClinic = '''
(NOT EXISTS (SELECT 1 FROM device_registration)
 OR s.org_id = (SELECT org_id FROM device_registration LIMIT 1)
 OR (s.org_id IS NULL AND m.id IS NOT NULL))''';

  static RoleLimits _limits(Object? raw) {
    if (raw is String && raw.isNotEmpty) {
      try {
        return RoleLimits.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } on Object {
        // unreadable limits are read as the strictest
      }
    }
    return const RoleLimits();
  }

  /// Follows one member's role (permissions and limits) as it syncs; used to rebuild the
  /// session when the role changes (spec 007 R10).
  static Stream<CurrentMember?> watchCurrent(AppDatabase db, String memberId) => db
      .watch('$_select WHERE s.id = ?', parameters: <Object?>[memberId])
      .map((List<DbRow> rows) => rows.isEmpty ? null : _row(rows.first).toCurrent());

  static SessionRow _row(DbRow r) {
    final Set<Permission> permissions = <Permission>{};
    final String? raw = r['permissions'] as String?;
    if (raw != null && raw.isNotEmpty) {
      try {
        (jsonDecode(raw) as Map<String, dynamic>).forEach((String key, dynamic value) {
          final Permission? p = Permission.fromValue(key);
          if (p != null && value == true) {
            permissions.add(p);
          }
        });
      } on Object {
        // An unreadable permission set grants nothing.
      }
    }
    return SessionRow(
      memberId: r['member_id']! as String,
      displayName: r['display_name']! as String,
      signInName: (r['sign_in_name'] as String?) ?? '',
      roleKey: RoleKey.fromValue(r['role_key'] as String?),
      permissions: permissions,
      limits: _limits(r['limits']),
      pinHash: r['pin_hash'] as String?,
      failedPinAttempts: (r['failed_pin_attempts'] as int?) ?? 0,
      pinBlocked: ((r['pin_blocked'] as int?) ?? 0) == 1,
      needsPasswordChange: ((r['needs_password_change'] as int?) ?? 0) == 1,
      sessionEnded: ((r['session_ended'] as int?) ?? 0) == 1,
    );
  }

  @override
  Future<String?> registeredDeviceId() async {
    final DbRow? row = await db.getOptional(
      'SELECT device_id FROM ${Tables.deviceRegistration} LIMIT 1',
    );
    return row?['device_id'] as String?;
  }

  @override
  Future<void> recordSignIn(MemberModel member) async {
    if (member.isSystem) {
      return;
    }
    final String now = clock.now().toUtc().toIso8601String();
    await db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal('DELETE FROM ${Tables.memberSessions} WHERE id = ?', <Object?>[
        member.id,
      ]);
      await tx.executeLocal(
        'INSERT INTO ${Tables.memberSessions} '
        '(id, ${MemberSessionsCols.memberId}, ${MemberSessionsCols.displayName}, '
        '${MemberSessionsCols.signedInAt}, ${MemberSessionsCols.lastUnlockAt}, '
        '${MemberSessionsCols.failedPinAttempts}, ${MemberSessionsCols.pinBlocked}, '
        '${MemberSessionsCols.needsPasswordChange}, ${MemberSessionsCols.signInName}, '
        '${MemberSessionsCols.roleKey}, ${MemberSessionsCols.permissions}, '
        '${MemberSessionsCols.pinHash}, ${MemberSessionsCols.orgId}, ${MemberSessionsCols.gender}, '
        '${MemberSessionsCols.locale}) '
        'VALUES (?, ?, ?, ?, ?, 0, 0, ?, ?, ?, ?, ?, ?, ?, ?)',
        <Object?>[
          member.id,
          member.id,
          member.displayName,
          now,
          now,
          member.mustChangePassword ? 1 : 0,
          member.signInName,
          member.roleKey.value,
          jsonEncode(<String, bool>{for (final Permission p in member.permissions) p.value: true}),
          member.pinHash,
          member.orgId,
          member.gender?.value,
          member.locale,
        ],
      );
    });
  }

  @override
  Future<List<String>> otherClinicMemberIds(String orgId) async {
    final List<DbRow> rows = await db.getAll(
      'SELECT s.id AS id FROM ${Tables.memberSessions} s LEFT JOIN ${Tables.members} m ON m.id = s.id '
      'WHERE (s.org_id IS NOT NULL AND s.org_id <> ?) '
      'OR (s.org_id IS NULL AND (m.id IS NULL OR m.org_id IS NOT ?))',
      <Object?>[orgId, orgId],
    );
    return <String>[for (final DbRow r in rows) r['id']! as String];
  }

  @override
  Future<void> removeSignIn(String memberId) {
    return db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal('DELETE FROM ${Tables.memberSessions} WHERE id = ?', <Object?>[
        memberId,
      ]);
    });
  }

  @override
  Stream<List<SessionRow>> watchSessions() {
    return db
        .watch(
          '$_select WHERE (CASE WHEN m.id IS NOT NULL THEN m.is_active ELSE 1 END) = 1 '
          'AND COALESCE(m.is_system, 0) = 0 '
          'AND $_thisClinic ORDER BY s.last_unlock_at DESC',
        )
        .map((List<DbRow> rows) => rows.map(_row).toList());
  }

  @override
  Future<SessionRow?> read(String memberId) async {
    final DbRow? row = await db.getOptional('$_select WHERE s.id = ?', <Object?>[memberId]);
    return row == null ? null : _row(row);
  }

  @override
  Future<List<String>> inactiveMemberIds() async {
    final List<DbRow> rows = await db.getAll(
      'SELECT s.id AS id FROM member_sessions s JOIN members m ON m.id = s.id '
      'WHERE m.is_active = 0',
    );
    return rows.map((DbRow r) => r['id']! as String).toList();
  }

  @override
  Future<void> recordFailedAttempt(String memberId, {required int failed, required bool blocked}) {
    return db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        'UPDATE ${Tables.memberSessions} SET ${MemberSessionsCols.failedPinAttempts} = ?, '
        '${MemberSessionsCols.pinBlocked} = ? WHERE id = ?',
        <Object?>[failed, blocked ? 1 : 0, memberId],
      );
    });
  }

  @override
  Future<void> recordUnlock(String memberId) {
    final String now = clock.now().toUtc().toIso8601String();
    return db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        'UPDATE ${Tables.memberSessions} SET ${MemberSessionsCols.failedPinAttempts} = 0, '
        '${MemberSessionsCols.lastUnlockAt} = ? WHERE id = ?',
        <Object?>[now, memberId],
      );
    });
  }

  @override
  Future<void> storePinHash(String memberId, String pinHash) {
    return db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        'UPDATE ${Tables.memberSessions} SET ${MemberSessionsCols.pinHash} = ?, '
        '${MemberSessionsCols.failedPinAttempts} = 0, ${MemberSessionsCols.pinBlocked} = 0 '
        'WHERE id = ?',
        <Object?>[pinHash, memberId],
      );
    });
  }

  @override
  Future<int> waitingChangesOf(String memberId) async {
    int count = 0;
    final List<DbRow> queued = await db.getAll('SELECT data FROM ps_crud');
    for (final DbRow r in queued) {
      try {
        final Map<String, dynamic> entry = jsonDecode(r['data']! as String) as Map<String, dynamic>;
        final Object? meta = entry['metadata'];
        if (meta is String && (jsonDecode(meta) as Map<String, dynamic>)['m'] == memberId) {
          count++;
        }
      } on Object {
        // A row we cannot read is not counted as this member's.
      }
    }
    final DbRow? parked = await db.getOptional(
      'SELECT COUNT(*) AS n FROM ${Tables.syncIssues} WHERE member_id = ? AND status = ?',
      <Object?>[memberId, 'open'],
    );
    return count + ((parked?['n'] as int?) ?? 0);
  }

  @override
  Future<List<String>> savedMemberIds() async {
    final List<DbRow> rows = await db.getAll('SELECT id FROM ${Tables.memberSessions}');
    return <String>[for (final DbRow r in rows) r['id']! as String];
  }

  @override
  Future<void> markSessionEnded(String memberId) {
    return db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        'UPDATE ${Tables.memberSessions} SET ${MemberSessionsCols.sessionEnded} = 1 '
        'WHERE id = ? AND COALESCE(${MemberSessionsCols.sessionEnded}, 0) = 0',
        <Object?>[memberId],
      );
    });
  }

  @override
  Future<void> clearNeedsPasswordChange(String memberId) {
    return db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        'UPDATE ${Tables.memberSessions} SET ${MemberSessionsCols.needsPasswordChange} = 0 '
        'WHERE id = ?',
        <Object?>[memberId],
      );
    });
  }
}
