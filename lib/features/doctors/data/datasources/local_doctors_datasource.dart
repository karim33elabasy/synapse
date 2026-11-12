import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/core/utils/phone_util.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/features/doctors/data/datasources/doctors_sql.dart';
import 'package:synapse/features/doctors/data/models/doctor_model.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_service_rule_entity.dart';
import 'package:synapse/features/doctors/domain/params/doctor_params.dart';
import 'package:uuid/uuid.dart';

/// The doctors on this PC (specs/003 T086). Every write is synced to the clinic.
class LocalDoctorsDatasource {
  const LocalDoctorsDatasource({required this.db, required this.identity, required this.clock});

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  Stream<List<DoctorEntity>> watchDoctors({String query = '', bool includeInactive = false}) {
    final ({String sql, List<Object?> args}) q = DoctorsSql.list(
      query: query,
      includeInactive: includeInactive,
    );
    return db
        .watch(q.sql, parameters: q.args)
        .map((List<DbRow> rows) => rows.map(DoctorModel.fromRow).toList());
  }

  Stream<DoctorEntity?> watchDoctor(String id) {
    final ({String sql, List<Object?> args}) q = DoctorsSql.one(id);
    return db
        .watch(q.sql, parameters: q.args)
        .map((List<DbRow> rows) => rows.isEmpty ? null : DoctorModel.fromRow(rows.first));
  }

  /// The doctor's own prices, item id to minor units, live (specs/003 T087).
  Stream<Map<String, int>> watchOwnPrices(String doctorId) {
    return db
        .watch(
          'SELECT item_id, price_minor FROM ${Tables.itemPrices} WHERE doctor_id = ? AND deleted_at IS NULL',
          parameters: <Object?>[doctorId],
        )
        .map(
          (List<DbRow> rows) => <String, int>{
            for (final DbRow r in rows) r['item_id']! as String: r['price_minor']! as int,
          },
        );
  }

  Stream<List<DoctorServiceRuleEntity>> watchServiceRules(String doctorId) {
    return db
        .watch(DoctorsSql.serviceRules, parameters: <Object?>[doctorId])
        .map((List<DbRow> rows) => rows.map(DoctorServiceRuleModel.fromRow).toList());
  }

  /// Creates or changes a doctor; returns its id, or [NameExistsWarning] when another doctor has the same
  /// name and it is not confirmed. A new doctor also gets its regular schedule (derived id).
  Future<Object> saveDoctor(SaveDoctorParams p) {
    final String? id = p.id;
    final String name = p.name.trim();
    final String title = (p.title ?? '').trim();
    final String notes = (p.notes ?? '').trim();
    final String phoneInput = (p.phoneInput ?? '').trim();
    final String? phone = phoneInput.isEmpty ? null : PhoneUtil.parse(phoneInput)?.e164;
    return db.writeTransaction((DbTransaction tx) async {
      final String wanted = SearchNormalizer.normalize(name);
      final List<DbRow> all = await tx.getAll(
        'SELECT id, name FROM ${Tables.doctors} WHERE deleted_at IS NULL',
      );
      final bool taken = all.any(
        (DbRow r) =>
            r['id'] != id && SearchNormalizer.normalize((r['name'] as String?) ?? '') == wanted,
      );
      if (taken && !p.confirmedDuplicate) {
        return const NameExistsWarning();
      }
      final Map<String, Object?> values = <String, Object?>{
        'name': name,
        'title': title.isEmpty ? null : title,
        'department_id': p.departmentId,
        'phone_e164': phone,
        'notes': notes.isEmpty ? null : notes,
        'branch_ids': DoctorModel.encodeBranches(p.branchIds),
        'offers_all_of_specialty': p.offersAllOfSpecialty ? 1 : 0,
        'search_text': SearchNormalizer.normalize(<String>[name, title, phone ?? ''].join(' ')),
      };

      if (id == null) {
        final String newId = const Uuid().v4();
        await tx.insert(Tables.doctors, <String, Object?>{...values, 'id': newId, 'is_active': 1});
        await tx.insert(Tables.doctorSchedules, <String, Object?>{
          'id': DeterministicId.of(identity.orgId, 'regular:$newId'),
          'doctor_id': newId,
          'kind': 'regular',
        });
        await _audit(tx, 'doctor_changed', newId, <String, Object?>{'created': true});
        return newId;
      }

      final DbRow? before = await tx.getOptional(
        'SELECT name, title, department_id, phone_e164, notes, branch_ids, offers_all_of_specialty '
        'FROM ${Tables.doctors} WHERE id = ?',
        <Object?>[id],
      );
      if (before == null) {
        throw const NotFoundException();
      }
      final List<String> changed = <String>[
        for (final String k in values.keys)
          if (k != 'search_text' && before[k] != values[k]) k,
      ];
      await tx.update(Tables.doctors, id, values);
      if (changed.isNotEmpty) {
        await _audit(tx, 'doctor_changed', id, <String, Object?>{'changed': changed});
      }
      return id;
    });
  }

  Future<void> setDoctorActive({required String id, required bool active}) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? row = await tx.getOptional(
        'SELECT id FROM ${Tables.doctors} WHERE id = ?',
        <Object?>[id],
      );
      if (row == null) {
        throw const NotFoundException();
      }
      await tx.update(Tables.doctors, id, <String, Object?>{'is_active': active ? 1 : 0});
      await _audit(tx, 'doctor_changed', id, <String, Object?>{'active': active});
    });
  }

  /// Adds, changes or removes (null rule) one service exception of a doctor. The id is derived from the
  /// doctor and the service, so setting the same rule twice keeps one row.
  Future<void> setServiceRule({
    required String doctorId,
    required String itemId,
    required OfferRule? rule,
  }) {
    final String id = DeterministicId.of(identity.orgId, 'offer:$doctorId:$itemId');
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? row = await tx.getOptional(
        'SELECT deleted_at FROM ${Tables.doctorServices} WHERE id = ?',
        <Object?>[id],
      );
      if (rule == null) {
        if (row == null || row['deleted_at'] != null) {
          return;
        }
        await tx.update(Tables.doctorServices, id, <String, Object?>{
          'deleted_at': clock.now().toUtc().toIso8601String(),
        });
      } else if (row == null) {
        await tx.insert(Tables.doctorServices, <String, Object?>{
          'id': id,
          'doctor_id': doctorId,
          'item_id': itemId,
          'rule': rule.value,
        });
      } else {
        await tx.update(Tables.doctorServices, id, <String, Object?>{
          'rule': rule.value,
          'deleted_at': null,
        });
      }
      await _audit(tx, 'doctor_changed', doctorId, <String, Object?>{
        'service': itemId,
        'rule': rule?.value ?? 'none',
      });
    });
  }

  /// Writes an `audit_log` row (insert-only: queued for upload, not readable on the PC).
  Future<void> _audit(DbTransaction tx, String action, String entityId, Map<String, Object?> diff) {
    return tx.insert(Tables.auditLog, <String, Object?>{
      'actor_member_id': identity.memberId,
      'entity': 'doctors',
      'entity_id': entityId,
      'action': action,
      'diff': jsonEncode(diff),
      'at': clock.now().toUtc().toIso8601String(),
    });
  }
}
