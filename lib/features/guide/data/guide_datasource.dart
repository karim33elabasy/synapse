import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/device_settings_cols.dart';
import 'package:synapse/core/db/cols/guide_marks_cols.dart';
import 'package:synapse/core/db/cols/members_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/guide/domain/guide_facts.dart';
import 'package:synapse/features/guide/domain/guide_settings.dart';
import 'package:synapse/features/guide/domain/help_state.dart';

/// The guided steps' own local data (specs/013): ticks, the clinic's guide settings, the member's
/// Help switch and who else holds a permission. Everything else comes from the desk's live data.
class LocalGuideDatasource {
  const LocalGuideDatasource({required this.db, required this.identity});

  final AppDatabase db;
  final CurrentIdentity identity;

  /// A Help change made offline, waiting for the server (`on`, `off` or `auto`).
  static const String helpPendingKey = 'help_pending';

  /// The days already reported to the server (`note_help_day`), as a JSON list of `yyyy-MM-dd`.
  static const String helpDaysSentKey = 'help_days_sent';

  /// This PC already said "Help is now off" (the note is shown once).
  static const String helpNoteShownKey = 'help_off_note_shown';

  /// The id two PCs give the same tick (uuid v5, the same on the server).
  String markId(String flow, String step, String subjectId) =>
      DeterministicId.of(identity.orgId, 'guide_mark|$flow|$step|$subjectId');

  /// Ticks of the last two days (older ones describe a finished day).
  Stream<Map<String, GuideMark>> watchMarks() => db
      .watch(
        'SELECT id, ${GuideMarksCols.flow}, ${GuideMarksCols.step}, ${GuideMarksCols.subjectId}, '
        '${GuideMarksCols.state} FROM ${Tables.guideMarks} '
        "WHERE ${CommonCols.deletedAt} IS NULL AND created_at >= datetime('now', '-2 days')",
      )
      .map(
        (List<DbRow> rows) => <String, GuideMark>{
          for (final DbRow r in rows)
            GuideMark.keyOf(
              r[GuideMarksCols.flow]! as String,
              r[GuideMarksCols.step]! as String,
              r[GuideMarksCols.subjectId]! as String,
            ): GuideMark(
              id: r['id']! as String,
              flow: r[GuideMarksCols.flow]! as String,
              step: r[GuideMarksCols.step]! as String,
              subjectId: r[GuideMarksCols.subjectId]! as String,
              skipped: r[GuideMarksCols.state] == 'skipped',
            ),
        },
      );

  /// Ticks (or skips) a step; the same row on every PC, sent through merge_row.
  Future<void> mark({
    required String flow,
    required String step,
    required String subjectKind,
    required String subjectId,
    required bool skipped,
    String? reason,
  }) async {
    final String id = markId(flow, step, subjectId);
    await db.writeTransaction((DbTransaction tx) async {
      final DbRow? old = await tx.getOptional(
        'SELECT id FROM ${Tables.guideMarks} WHERE id = ?',
        <Object?>[id],
      );
      final DbRow row = <String, Object?>{
        GuideMarksCols.branchId: identity.branchId,
        GuideMarksCols.flow: flow,
        GuideMarksCols.step: step,
        GuideMarksCols.subjectKind: subjectKind,
        GuideMarksCols.subjectId: subjectId,
        GuideMarksCols.state: skipped ? 'skipped' : 'done',
        GuideMarksCols.reason: reason,
        CommonCols.deletedAt: null,
      };
      if (old == null) {
        await tx.insert(Tables.guideMarks, <String, Object?>{'id': id, ...row});
      } else {
        await tx.update(Tables.guideMarks, id, row);
      }
    });
  }

  /// Undoes a tick (a soft delete, so every PC sees it undone).
  Future<void> unmark(String flow, String step, String subjectId) async {
    final String id = markId(flow, step, subjectId);
    await db.writeTransaction((DbTransaction tx) async {
      final DbRow? old = await tx.getOptional(
        'SELECT id FROM ${Tables.guideMarks} WHERE id = ?',
        <Object?>[id],
      );
      if (old != null) {
        await tx.update(Tables.guideMarks, id, <String, Object?>{
          CommonCols.deletedAt: DateTime.now().toUtc().toIso8601String(),
        });
      }
    });
  }

  /// The clinic's guide settings (`organizations.settings.guide`).
  Stream<GuideSettings> watchSettings() => db
      .watch(
        "SELECT json_extract(settings, '\$.guide') AS guide FROM ${Tables.organizations} LIMIT 1",
      )
      .map((List<DbRow> rows) {
        final Object? raw = rows.isEmpty ? null : rows.first['guide'];
        return GuideSettings.fromJson(raw is String ? jsonDecode(raw) : null);
      });

  /// This member's Help switch, with a change made offline shown at once.
  Stream<HelpState> watchHelp() => db
      .watch(
        'SELECT m.${MembersCols.helpMode} AS mode, m.${MembersCols.helpDays} AS days, '
        '(SELECT ${DeviceSettingsCols.value} FROM ${Tables.deviceSettings} WHERE ${CommonCols.id} = ?) AS pending, '
        '(SELECT ${DeviceSettingsCols.value} FROM ${Tables.deviceSettings} WHERE ${CommonCols.id} = ?) AS note '
        'FROM ${Tables.members} m WHERE m.id = ?',
        parameters: <Object?>[
          _scoped(helpPendingKey),
          _scoped(helpNoteShownKey),
          identity.memberId,
        ],
      )
      .map((List<DbRow> rows) {
        final DbRow? r = rows.isEmpty ? null : rows.first;
        final String? pending = r?['pending'] as String?;
        final String? stored = r?['mode'] as String?;
        final String? mode = pending == null ? stored : (pending == 'auto' ? null : pending);
        return HelpState(
          mode: mode,
          days: (r?['days'] as num?)?.toInt() ?? 0,
          noteShown: r?['note'] != null,
        );
      });

  Future<void> setPendingHelp(String? mode) => _setLocal(helpPendingKey, mode ?? 'auto');

  Future<void> clearPendingHelp() => _deleteLocal(helpPendingKey);

  Future<String?> pendingHelp() async {
    final DbRow? r = await db.getOptional(
      'SELECT ${DeviceSettingsCols.value} AS v FROM ${Tables.deviceSettings} WHERE ${CommonCols.id} = ?',
      <Object?>[_scoped(helpPendingKey)],
    );
    return r?['v'] as String?;
  }

  Future<void> noteShown() => _setLocal(helpNoteShownKey, '1');

  /// Days already reported, so `note_help_day` is called once per day per member on this PC.
  Future<Set<String>> sentDays() async {
    final DbRow? r = await db.getOptional(
      'SELECT ${DeviceSettingsCols.value} AS v FROM ${Tables.deviceSettings} WHERE ${CommonCols.id} = ?',
      <Object?>[_scoped(helpDaysSentKey)],
    );
    final Object? v = r?['v'];
    if (v is! String) {
      return <String>{};
    }
    final Object? list = jsonDecode(v);
    return list is List ? list.whereType<String>().toSet() : <String>{};
  }

  Future<void> addSentDay(String day) async {
    final List<String> days =
        (await sentDays()
              ..add(day))
            .toList()
          ..sort();
    await _setLocal(
      helpDaysSentKey,
      jsonEncode(days.length > 20 ? days.sublist(days.length - 20) : days),
    );
  }

  /// Permissions held by another active member who works in this branch (research R4).
  Stream<Set<String>> watchOthersPermissions() => db
      .watch(
        'SELECT r.permissions AS p, r.limits AS l FROM ${Tables.members} m '
        'JOIN ${Tables.roles} r ON r.id = m.${MembersCols.roleId} '
        'WHERE m.${MembersCols.isActive} = 1 AND m.id <> ?',
        parameters: <Object?>[identity.memberId],
      )
      .map((List<DbRow> rows) {
        final Set<String> out = <String>{};
        for (final DbRow r in rows) {
          if (!_inBranch(r['l'])) {
            continue;
          }
          final Object? p = r['p'] is String ? jsonDecode(r['p']! as String) : null;
          if (p is Map) {
            for (final MapEntry<dynamic, dynamic> e in p.entries) {
              if (e.value == true || e.value == 'true' || e.value == 1) {
                out.add('${e.key}');
              }
            }
          }
        }
        return out;
      });

  bool _inBranch(Object? limits) {
    final Object? l = limits is String ? jsonDecode(limits) : null;
    if (l is! Map) {
      return true;
    }
    final Object? b = l['branch_ids'];
    return b is! List || b.contains(identity.branchId);
  }

  String _scoped(String key) => '$key:${identity.memberId}';

  Future<void> _setLocal(String key, String value) => db.writeTransaction((DbTransaction tx) async {
    await tx.executeLocal(
      'INSERT OR REPLACE INTO ${Tables.deviceSettings} (${CommonCols.id}, ${DeviceSettingsCols.value}) VALUES (?, ?)',
      <Object?>[_scoped(key), value],
    );
  });

  Future<void> _deleteLocal(String key) => db.writeTransaction((DbTransaction tx) async {
    await tx.executeLocal(
      'DELETE FROM ${Tables.deviceSettings} WHERE ${CommonCols.id} = ?',
      <Object?>[_scoped(key)],
    );
  });
}
