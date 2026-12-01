import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/usecases/combine_latest.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/booking/data/datasources/booking_sql.dart';
import 'package:synapse/features/booking/data/models/appointment_model.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/rules/booking_numbers.dart';
import 'package:synapse/features/conflicts/data/conflicts_sql.dart';
import 'package:synapse/features/conflicts/domain/booking_conflict.dart';
import 'package:synapse/features/conflicts/domain/conflict_detector.dart';
import 'package:synapse/features/conflicts/domain/conflicts_repository.dart';
import 'package:synapse/features/doctors/data/models/schedule_model.dart';

/// Reads open conflicts (synced and locally detected) and applies the fixes (slice 010 T085).
class LocalConflictsDatasource {
  const LocalConflictsDatasource({
    required this.db,
    required this.identity,
    required this.clock,
    required this.settings,
  });

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  /// The branch's resolved policy, used for the local preview of `over_limit`.
  final Stream<BookingSettings> Function(String branchId) settings;

  String get _stamp => clock.now().toUtc().toIso8601String();

  // ---- reads -------------------------------------------------------------------------------

  Stream<List<BookingConflict>> watchOpen(String branchId) {
    final String today = ScheduleModel.formatDate(
      ClinicTime.at(clock.now(), ClinicTime.clinicZone).date,
    );
    final Stream<List<BookingConflict>> synced = db
        .watch(ConflictsSql.openByBranch, parameters: <Object?>[branchId])
        .map((List<DbRow> r) => <BookingConflict>[for (final DbRow c in r) ?conflictFromRow(c)]);
    final Stream<List<BookingConflict>> local =
        combineLatest3<List<DbRow>, List<DbRow>, BookingSettings, List<BookingConflict>>(
          db.watch(ConflictsSql.apptsFrom, parameters: <Object?>[branchId, today]),
          db.watch(ConflictsSql.periods, parameters: <Object?>[branchId]),
          settings(branchId),
          (List<DbRow> a, List<DbRow> p, BookingSettings s) => detect(
            orgId: identity.orgId,
            appts: <ApptLite>[for (final DbRow r in a) _lite(r)],
            periods: <PeriodLite>[for (final DbRow r in p) _period(r)],
            settings: s,
          ),
        );
    return combineLatest2<List<BookingConflict>, List<BookingConflict>, List<BookingConflict>>(
      synced,
      local,
      mergeById,
    );
  }

  Stream<List<BookingConflict>> watchForAppointment(String appointmentId) async* {
    final DbRow? row = await db.getOptional(ConflictsSql.one, <Object?>[appointmentId]);
    if (row == null) {
      yield const <BookingConflict>[];
      return;
    }
    yield* watchOpen(row['branch_id']! as String).map(
      (List<BookingConflict> l) => <BookingConflict>[
        for (final BookingConflict c in l)
          if (c.appointmentIds.contains(appointmentId)) c,
      ],
    );
  }

  Future<List<ConflictBooking>> bookings(List<String> ids) async {
    if (ids.isEmpty) {
      return const <ConflictBooking>[];
    }
    final String marks = List<String>.filled(ids.length, '?').join(',');
    final List<DbRow> rows = await db.getAll(BookingSql.byIds(marks), ids);
    final List<DbRow> origins = await db.getAll('${ConflictsSql.origins}($marks)', ids);
    final Map<String, DbRow> by = <String, DbRow>{
      for (final DbRow o in origins) o['id']! as String: o,
    };
    return <ConflictBooking>[
      for (final DbRow r in rows)
        ConflictBooking(
          appointment: AppointmentModel.fromRow(r),
          origin: BookingOrigin(
            createdBy: by[r['id']]?['created_by'] as String?,
            deviceId: by[r['id']]?['device_id'] as String?,
            createdAt: DateTime.tryParse((by[r['id']]?['created_at'] as String?) ?? ''),
          ),
        ),
    ];
  }

  Future<int> nextNumber(String doctorId, String branchId, String date, String periodId) async {
    final DbRow? row = await db.getOptional(ConflictsSql.maxNo, <Object?>[
      doctorId,
      branchId,
      date,
      periodId,
    ]);
    return ((row?['n'] as num?)?.toInt() ?? 0) + 1;
  }

  Future<List<PeriodTarget>> otherPeriods(
    String doctorId,
    String branchId,
    String date,
    String except,
  ) async {
    final int? weekday = DateTime.tryParse(date)?.weekday;
    final BookingSettings s = await settings(branchId).first;
    final List<DbRow> rows = await db.getAll(ConflictsSql.doctorPeriods, <Object?>[
      doctorId,
      branchId,
    ]);
    final List<PeriodTarget> out = <PeriodTarget>[];
    for (final DbRow r in rows) {
      final String id = r['id']! as String;
      if (id == except || (r['weekday'] as num?)?.toInt() != weekday) {
        continue;
      }
      final DbRow? c = await db.getOptional(ConflictsSql.periodCount, <Object?>[
        doctorId,
        branchId,
        date,
        id,
      ]);
      out.add(
        PeriodTarget(
          id: id,
          startsMin: _min(r['starts']),
          endsMin: _min(r['ends']),
          label: r['label'] as String?,
          taken: (c?['n'] as num?)?.toInt() ?? 0,
          max: s.periodMax,
        ),
      );
    }
    out.sort((PeriodTarget a, PeriodTarget b) => a.startsMin.compareTo(b.startsMin));
    return out;
  }

  static int _min(Object? v) {
    if (v is num) return v.toInt();
    final List<String> p = '$v'.split(':');
    return p.length >= 2 ? (int.tryParse(p[0]) ?? 0) * 60 + (int.tryParse(p[1]) ?? 0) : 0;
  }

  // ---- fixes -------------------------------------------------------------------------------

  Future<int> giveNextNumber(String id) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow a = await _appt(tx, id);
      final String? period = a['period_id'] as String?;
      if (period == null) {
        throw const ValidationFailure(field: 'period', messageKey: 'validation_required');
      }
      final int no = await _next(tx, a, period);
      await tx.update(Tables.appointments, id, <String, Object?>{AppointmentsCols.bookingNo: no});
      await _audit(tx, 'conflict_renumbered', id, <String, Object?>{'booking_no': no});
      return no;
    });
  }

  Future<int?> moveToPeriod(String id, String periodId) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow a = await _appt(tx, id);
      final bool numbered = a['booking_mode'] == AppointmentBookingMode.bookingOrder.value;
      final int? no = numbered ? await _next(tx, a, periodId) : null;
      await tx.update(Tables.appointments, id, <String, Object?>{
        AppointmentsCols.periodId: periodId,
        AppointmentsCols.bookingNo: no,
      });
      await _audit(tx, 'conflict_moved', id, <String, Object?>{
        'period_id': periodId,
        'booking_no': no,
      });
      return no;
    });
  }

  Future<void> keepBoth(
    String id, {
    required String reasonCode,
    String? reasonText,
    String? approvalId,
  }) {
    return db.writeTransaction((DbTransaction tx) async {
      await _appt(tx, id);
      await tx.update(Tables.appointments, id, <String, Object?>{
        AppointmentsCols.isExtra: 1,
        AppointmentsCols.extraReasonCode: reasonCode,
        AppointmentsCols.extraReasonText: reasonText,
        AppointmentsCols.extraBy: identity.memberId,
        AppointmentsCols.extraApprovalId: approvalId,
      });
      await _audit(tx, 'conflict_kept_both', id, <String, Object?>{'reason': reasonCode});
    });
  }

  Future<DbRow> _appt(DbTransaction tx, String id) async {
    final DbRow? a = await tx.getOptional(ConflictsSql.one, <Object?>[id]);
    if (a == null) {
      throw const NotFoundFailure();
    }
    return a;
  }

  Future<int> _next(DbTransaction tx, DbRow a, String periodId) async {
    final DbRow? row = await tx.getOptional(ConflictsSql.maxNo, <Object?>[
      a['doctor_id'],
      a['branch_id'],
      a['date'],
      periodId,
    ]);
    return ((row?['n'] as num?)?.toInt() ?? 0) + 1;
  }

  Future<void> _audit(DbTransaction tx, String action, String id, Map<String, Object?> diff) {
    return tx.insert(Tables.auditLog, <String, Object?>{
      'actor_member_id': identity.memberId,
      'entity': 'appointments',
      'entity_id': id,
      'action': action,
      'diff': jsonEncode(diff),
      'at': _stamp,
    });
  }

  // ---- mapping -----------------------------------------------------------------------------

  static BookingConflict? conflictFromRow(DbRow c) {
    final ConflictKind? kind = ConflictKind.fromWire(c['kind'] as String?);
    if (kind == null) {
      return null;
    }
    return BookingConflict(
      id: c['id']! as String,
      kind: kind,
      doctorId: c['doctor_id']! as String,
      branchId: c['branch_id']! as String,
      date: c['date']! as String,
      periodId: c['period_id'] as String?,
      appointmentIds: _list(c['appointment_ids']),
      detail: _map(c['detail']),
    );
  }

  /// Synced rows win; a locally detected conflict is added only when its id is not synced yet.
  static List<BookingConflict> mergeById(
    List<BookingConflict> synced,
    List<BookingConflict> local,
  ) {
    final Set<String> ids = <String>{for (final BookingConflict c in synced) c.id};
    return <BookingConflict>[
      ...synced,
      for (final BookingConflict c in local)
        if (!ids.contains(c.id)) c,
    ];
  }

  static ApptLite _lite(DbRow r) => ApptLite(
    id: r['id']! as String,
    doctorId: r['doctor_id']! as String,
    coveredForDoctorId: r['covered_for_doctor_id'] as String?,
    branchId: r['branch_id']! as String,
    date: r['date']! as String,
    status: (r['status'] as String?) ?? 'booked',
    periodId: r['period_id'] as String?,
    bookingMode: (r['booking_mode'] as String?) ?? 'fixed_time',
    bookingNo: (r['booking_no'] as num?)?.toInt(),
    contactId: r['contact_id'] as String?,
    startAt: _at(r['date'] as String?, r['starts'] as String?),
    endAt: _at(r['date'] as String?, r['ends'] as String?),
    isExtra: r['is_extra'] == 1 || r['is_extra'] == true,
    holdCounts: r['hold_counts'] as String?,
  );

  static PeriodLite _period(DbRow r) => PeriodLite(
    id: r['id']! as String,
    doctorId: r['doctor_id']! as String,
    branchId: r['branch_id']! as String,
    deletedAt: DateTime.tryParse((r['deleted_at'] as String?) ?? ''),
  );

  static DateTime? _at(String? date, String? clock) {
    if (date == null || clock == null) {
      return null;
    }
    return DateTime.tryParse('${date}T$clock');
  }

  static List<String> _list(Object? raw) {
    if (raw is! String) return const <String>[];
    try {
      final Object? v = jsonDecode(raw);
      return v is List ? v.map((Object? e) => '$e').toList() : const <String>[];
    } on FormatException {
      return const <String>[];
    }
  }

  static Map<String, Object?> _map(Object? raw) {
    if (raw is! String) return const <String, Object?>{};
    try {
      final Object? v = jsonDecode(raw);
      return v is Map ? v.cast<String, Object?>() : const <String, Object?>{};
    } on FormatException {
      return const <String, Object?>{};
    }
  }
}
