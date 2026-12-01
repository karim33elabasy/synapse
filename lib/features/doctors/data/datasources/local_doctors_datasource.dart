import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/doctors_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/combine_latest.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/core/utils/phone_util.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/features/doctors/data/datasources/doctors_sql.dart';
import 'package:synapse/features/doctors/data/models/clinic_calendar_model.dart';
import 'package:synapse/features/doctors/data/models/doctor_model.dart';
import 'package:synapse/features/doctors/data/models/schedule_model.dart';
import 'package:synapse/features/doctors/domain/entities/clinic_calendar_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_service_rule_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_week_entry_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/entities/schedule_entity.dart';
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

  Stream<List<DoctorServiceRuleEntity>> watchAllServiceRules() {
    return db
        .watch(
          'SELECT doctor_id, item_id, rule FROM ${Tables.doctorServices} WHERE deleted_at IS NULL',
        )
        .map((List<DbRow> rows) => rows.map(DoctorServiceRuleModel.fromRow).toList());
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
    final String spoken = (p.spokenName ?? '').trim();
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
        'gender': p.gender?.value,
        'spoken_name': spoken.isEmpty ? null : spoken,
        if (p.shownOnline != null) DoctorsCols.shownOnline: p.shownOnline! ? 1 : 0,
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
        'SELECT name, title, department_id, phone_e164, notes, branch_ids, offers_all_of_specialty, gender, spoken_name, shown_online '
        'FROM ${Tables.doctors} WHERE id = ?',
        <Object?>[id],
      );
      if (before == null) {
        throw const NotFoundException();
      }
      final List<String> changed = <String>[
        for (final String k in values.keys)
          if (k != 'search_text' &&
              (before[k] ?? (k == DoctorsCols.shownOnline ? 1 : null)) != values[k])
            k,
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

  /// Saves the doctor's own follow-up rule as JSON (null = like the specialty).
  Future<void> setDoctorFollowUp({required String id, required Map<String, Object?>? policy}) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? row = await tx.getOptional(
        'SELECT id FROM ${Tables.doctors} WHERE id = ?',
        <Object?>[id],
      );
      if (row == null) {
        throw const NotFoundException();
      }
      await tx.update(Tables.doctors, id, <String, Object?>{
        'follow_up': policy == null ? null : jsonEncode(policy),
      });
      await _audit(tx, 'doctor_changed', id, <String, Object?>{'follow_up': policy});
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

  Stream<List<DoctorBranchEntity>> watchBranches() {
    return db
        .watch('SELECT id, name FROM ${Tables.branches} WHERE is_active = 1 ORDER BY name')
        .map(
          (List<DbRow> rows) => <DoctorBranchEntity>[
            for (final DbRow r in rows)
              DoctorBranchEntity(id: r['id']! as String, name: (r['name'] as String?) ?? ''),
          ],
        );
  }

  /// The clinic's time zone and week start, from the synced organizations row (specs/003 T107).
  Stream<ClinicCalendarEntity> watchClinicCalendar() {
    return db
        .watch('SELECT timezone, settings FROM organizations LIMIT 1')
        .map(
          (List<DbRow> rows) => rows.isEmpty
              ? const ClinicCalendarEntity(
                  timezone: ClinicCalendarEntity.defaultTimezone,
                  weekStart: DateTime.saturday,
                )
              : ClinicCalendarModel.fromRow(rows.first),
        );
  }

  static const String _periodSelect =
      'SELECT p.id, p.schedule_id, p.doctor_id, p.branch_id, p.weekday, p.starts, p.ends, p.room, p.label, p.policy, '
      'b.name AS branch_name FROM ${Tables.doctorPeriods} p '
      'LEFT JOIN ${Tables.branches} b ON b.id = p.branch_id ';

  /// The doctors who work in [branchId] with their schedules and periods there (specs/003 T106). Three
  /// reactive queries (doctors, schedules, periods of the branch), combined here.
  Stream<List<DoctorWeekEntry>> watchBranchWeek(String branchId) {
    final ({String sql, List<Object?> args}) doctorQuery = DoctorsSql.list(
      query: '',
      includeInactive: false,
    );
    final Stream<List<DoctorEntity>> doctors = db
        .watch(doctorQuery.sql, parameters: doctorQuery.args)
        .map((List<DbRow> rows) => rows.map(DoctorModel.fromRow).toList());
    final Stream<List<ScheduleEntity>> schedules = db
        .watch(
          'SELECT id, doctor_id, kind, valid_from, valid_to, label FROM ${Tables.doctorSchedules} WHERE deleted_at IS NULL',
        )
        .map((List<DbRow> rows) => rows.map(ScheduleModel.fromRow).toList());
    final Stream<List<PeriodEntity>> periods = db
        .watch(
          '$_periodSelect WHERE p.deleted_at IS NULL AND p.branch_id = ?',
          parameters: <Object?>[branchId],
        )
        .map((List<DbRow> rows) => rows.map(PeriodModel.fromRow).toList());
    return combineLatest3<
      List<DoctorEntity>,
      List<ScheduleEntity>,
      List<PeriodEntity>,
      List<DoctorWeekEntry>
    >(
      doctors,
      schedules,
      periods,
      (List<DoctorEntity> ds, List<ScheduleEntity> ss, List<PeriodEntity> ps) => <DoctorWeekEntry>[
        for (final DoctorEntity d in ds)
          if (d.worksIn(branchId))
            DoctorWeekEntry(
              doctor: d,
              schedules: <ScheduleEntity>[
                for (final ScheduleEntity s in ss)
                  if (s.doctorId == d.id) s,
              ],
              periods: <PeriodEntity>[
                for (final PeriodEntity p in ps)
                  if (p.doctorId == d.id) p,
              ],
            ),
      ],
    );
  }

  Stream<List<ScheduleEntity>> watchSchedules(String doctorId) {
    return db
        .watch(
          'SELECT id, doctor_id, kind, valid_from, valid_to, label FROM ${Tables.doctorSchedules} '
          'WHERE doctor_id = ? AND deleted_at IS NULL ORDER BY kind, valid_from',
          parameters: <Object?>[doctorId],
        )
        .map((List<DbRow> rows) => rows.map(ScheduleModel.fromRow).toList());
  }

  Stream<List<PeriodEntity>> watchPeriods(String scheduleId) {
    return db
        .watch(
          'SELECT p.id, p.schedule_id, p.doctor_id, p.branch_id, p.weekday, p.starts, p.ends, p.room, p.label, p.policy, '
          'b.name AS branch_name FROM ${Tables.doctorPeriods} p '
          'LEFT JOIN ${Tables.branches} b ON b.id = p.branch_id '
          'WHERE p.schedule_id = ? AND p.deleted_at IS NULL ORDER BY p.weekday, p.starts',
          parameters: <Object?>[scheduleId],
        )
        .map((List<DbRow> rows) => rows.map(PeriodModel.fromRow).toList());
  }

  /// Adds or changes a dated schedule (specs/003 T099). Dates are stored as `YYYY-MM-DD`.
  Future<String> saveDatedSchedule(SaveDatedScheduleParams p) {
    return db.writeTransaction((DbTransaction tx) async {
      final Map<String, Object?> values = <String, Object?>{
        'doctor_id': p.doctorId,
        'kind': ScheduleKind.dated.value,
        'valid_from': ScheduleModel.formatDate(p.from),
        'valid_to': ScheduleModel.formatDate(p.to),
        'label': (p.label ?? '').trim().isEmpty ? null : p.label!.trim(),
      };
      if (p.id == null) {
        final String newId = const Uuid().v4();
        await tx.insert(Tables.doctorSchedules, <String, Object?>{...values, 'id': newId});
        await _auditRow(tx, 'doctor_schedules', 'schedule_changed', newId, <String, Object?>{
          'created': true,
        }, null);
        return newId;
      }
      await tx.update(Tables.doctorSchedules, p.id!, values);
      await _auditRow(tx, 'doctor_schedules', 'schedule_changed', p.id!, <String, Object?>{
        'changed': true,
      }, null);
      return p.id!;
    });
  }

  /// Adds or changes one period. A reason goes to the audit log (`period_changed`), with the new times.
  Future<void> savePeriod(SavePeriodParams params) {
    final PeriodEntity p = params.period;
    final String reason = (params.reason ?? '').trim();
    return db.writeTransaction((DbTransaction tx) async {
      final Map<String, Object?> values = <String, Object?>{
        'schedule_id': p.scheduleId,
        'doctor_id': p.doctorId,
        'branch_id': p.branchId,
        'weekday': p.weekday,
        'starts': PeriodModel.formatClock(p.startsMin),
        'ends': PeriodModel.formatClock(p.endsMin),
        'room': (p.room ?? '').trim().isEmpty ? null : p.room!.trim(),
        'label': (p.label ?? '').trim().isEmpty ? null : p.label!.trim(),
        DoctorPeriodsCols.policy: p.policy?.wire,
      };
      final String id = p.id.isEmpty ? const Uuid().v4() : p.id;
      if (p.id.isEmpty) {
        await tx.insert(Tables.doctorPeriods, <String, Object?>{...values, 'id': id});
      } else {
        await tx.update(Tables.doctorPeriods, id, values);
      }
      if (reason.isNotEmpty) {
        await _auditRow(tx, 'doctor_periods', 'period_changed', id, <String, Object?>{
          'weekday': p.weekday,
          'starts': values['starts'],
          'ends': values['ends'],
          'branch_id': p.branchId,
        }, reason);
      }
    });
  }

  /// Ends a period (soft delete). A reason goes to the audit log (`period_ended`).
  Future<void> endPeriod(EndPeriodParams params) {
    final PeriodEntity p = params.period;
    final String reason = (params.reason ?? '').trim();
    return db.writeTransaction((DbTransaction tx) async {
      await tx.update(Tables.doctorPeriods, p.id, <String, Object?>{
        'deleted_at': clock.now().toUtc().toIso8601String(),
      });
      if (reason.isNotEmpty) {
        await _auditRow(tx, 'doctor_periods', 'period_ended', p.id, <String, Object?>{
          'weekday': p.weekday,
          'starts': PeriodModel.formatClock(p.startsMin),
          'ends': PeriodModel.formatClock(p.endsMin),
        }, reason);
      }
    });
  }

  /// Writes an audit row for any entity, with the reason when one was typed.
  Future<void> _auditRow(
    DbTransaction tx,
    String entity,
    String action,
    String entityId,
    Map<String, Object?> diff,
    String? reason,
  ) {
    return tx.insert(Tables.auditLog, <String, Object?>{
      'actor_member_id': identity.memberId,
      'entity': entity,
      'entity_id': entityId,
      'action': action,
      'diff': jsonEncode(diff),
      'reason': reason,
      'at': clock.now().toUtc().toIso8601String(),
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
