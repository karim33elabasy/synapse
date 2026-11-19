import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/builtin_flags.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/cols/staff_tasks_cols.dart';
import 'package:synapse/core/db/event_keys.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/usecases/combine_latest.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/call_items/data/call_items_sql.dart';
import 'package:synapse/features/call_items/domain/call_grouping.dart';
import 'package:synapse/features/call_items/domain/call_item.dart';
import 'package:synapse/features/doctor_day/data/local_doctor_day_datasource.dart';

/// Call items in local SQLite. Every write is synced through `merge_row`: opening comes with a
/// choice (appointments.manage), working the calls needs appointments.view (specs/011 US3).
class LocalCallItemsDatasource {
  const LocalCallItemsDatasource({required this.db, required this.identity, required this.clock});

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  /// The same id on every PC for the same change, booking and application [round], so two PCs
  /// write one row. Round 0 is the first application; after "Back today" closed it, applying the
  /// absence again opens round 1, and so on: a closed item is never opened again, and the new
  /// round starts with no tries.
  String idOf(String sourceId, String appointmentId, [int round = 0]) => DeterministicId.of(
    identity.orgId,
    round == 0 ? 'call_item|$sourceId|$appointmentId' : 'call_item|$sourceId|$appointmentId|$round',
  );

  /// Rounds looked at before giving up (an absence undone and applied again this many times).
  static const int _maxRounds = 100;

  /// The doctor's day override the items belong to (the same id the doctor's day writes).
  String sourceOf(String branchId, String doctorId, String date) =>
      LocalDoctorDayDatasource.statusIdOf(identity.orgId, branchId, doctorId, date);

  Stream<List<CallItem>> watchBranch(String branchId, String fromDate) => combineLatest2(
    db.watch(CallItemsSql.openOfBranch, parameters: <Object?>[branchId, fromDate]),
    db.watch(CallItemsSql.triesOfBranch, parameters: <Object?>[branchId, fromDate]),
    (List<DbRow> rows, List<DbRow> tries) => CallItemsSql.items(rows, tries, now: clock.now()),
  );

  Stream<List<CallItem>> watchDoctorDay(String branchId, String doctorId, String date) {
    final String source = sourceOf(branchId, doctorId, date);
    return combineLatest2(
      db.watch(CallItemsSql.ofSource, parameters: <Object?>[source]),
      db.watch(CallItemsSql.triesOfSource, parameters: <Object?>[source]),
      (List<DbRow> rows, List<DbRow> tries) => CallItemsSql.items(rows, tries, now: clock.now()),
    );
  }

  Future<void> open(List<CallItemDraft> drafts) => db.writeTransaction((DbTransaction tx) async {
    for (final CallItemDraft d in drafts) {
      final String source = sourceOf(d.appointment.branchId, d.doctorId, d.date);
      final DbRow row = <String, Object?>{
        CallItemsCols.branchId: d.appointment.branchId,
        CallItemsCols.appointmentId: d.appointment.id,
        CallItemsCols.contactId: d.appointment.contactId,
        CallItemsCols.reason: CallItem.ruleKey,
        CallItemsCols.sourceId: source,
        CallItemsCols.doctorId: d.doctorId,
        CallItemsCols.date: d.date,
        CallItemsCols.change: d.change.value,
        CallItemsCols.newDoctorId: d.newDoctorId,
        CallItemsCols.newDate: d.newDate,
        CallItemsCols.newStartsMin: d.newStartsMin,
        CallItemsCols.status: 'open',
      };
      // The first round whose item is not closed: still open (the same application, changed
      // again) is updated; none yet is a new application with fresh tries.
      for (int round = 0; round < _maxRounds; round++) {
        final String id = idOf(source, d.appointment.id, round);
        final DbRow? existing = await tx.getOptional(CallItemsSql.statusOf, <Object?>[id]);
        if (existing == null) {
          await tx.insert(Tables.callItems, <String, Object?>{
            CommonCols.id: id,
            ...row,
            // The booking as it was, before the change moved it.
            CallItemsCols.wasDate: d.appointment.date,
            CallItemsCols.wasStartsMin: d.appointment.startsMin,
          });
          break;
        }
        if (existing[CallItemsCols.status] != 'closed') {
          await tx.update(Tables.callItems, id, row);
          break;
        }
      }
    }
  });

  Future<void> record(CallItem item, CallTryOutcome outcome, {String? note}) =>
      db.writeTransaction((DbTransaction tx) async {
        final String n = (note ?? '').trim();
        await tx.insert(Tables.reminderCalls, <String, Object?>{
          ReminderCallsCols.branchId: item.branchId,
          ReminderCallsCols.appointmentId: item.appointment.id,
          ReminderCallsCols.contactId: item.appointment.contactId,
          ReminderCallsCols.ruleKey: CallItem.ruleKey,
          ReminderCallsCols.callItemId: item.id,
          ReminderCallsCols.outcome: outcome.value,
          ReminderCallsCols.note: n.isEmpty ? null : n,
          ReminderCallsCols.calledAt: clock.now().toUtc().toIso8601String(),
          ReminderCallsCols.calledBy: identity.memberId,
        });
      });

  /// Every call item of an absence (specs/011 US3), open or closed, live.
  Stream<List<CallItem>> watchAbsence(String absenceId) => combineLatest2(
    db.watch(CallItemsSql.ofAbsence, parameters: <Object?>[absenceId]),
    db.watch(CallItemsSql.triesOfAbsence, parameters: <Object?>[absenceId]),
    (List<DbRow> rows, List<DbRow> tries) => CallItemsSql.items(rows, tries, now: clock.now()),
  );

  /// The same id on every PC for the call of one booking in an absence and [round] (a closed item
  /// is never opened again: a later choice opens the next round).
  static String absenceItemIdOf(String orgId, String absenceId, String appointmentId, int round) =>
      DeterministicId.of(orgId, 'call_item|absence|$absenceId|$appointmentId|$round');

  /// specs/011 US3: after a choice, in the choice's own write, the booking's call item is opened,
  /// or the open one takes the new change. It is grouped with the patient's other bookings in the
  /// absence (`group_key`), and keeps the booking as it was and the prices. `source_id` stays empty:
  /// the absence, not one day's row, is what the call is about.
  static Future<void> openForAbsenceIn(
    DbTransaction tx, {
    required String orgId,
    required AbsenceCallDraft d,
  }) async {
    final DbRow row = <String, Object?>{
      CallItemsCols.branchId: d.appointment.branchId,
      CallItemsCols.appointmentId: d.appointment.id,
      CallItemsCols.contactId: d.appointment.contactId,
      CallItemsCols.reason: CallItem.ruleKey,
      CallItemsCols.absenceId: d.absenceId,
      CallItemsCols.groupKey: d.groupKey,
      CallItemsCols.doctorId: d.doctorId,
      CallItemsCols.date: d.appointment.date,
      CallItemsCols.change: d.change.value,
      CallItemsCols.newDoctorId: d.newDoctorId,
      CallItemsCols.newDate: d.newDate,
      CallItemsCols.newStartsMin: d.newStartsMin,
      CallItemsCols.oldPriceMinor: d.oldPriceMinor,
      CallItemsCols.newPriceMinor: d.newPriceMinor,
      CallItemsCols.status: 'open',
    };
    for (int round = 0; round < _maxRounds; round++) {
      final String id = absenceItemIdOf(orgId, d.absenceId, d.appointment.id, round);
      final DbRow? existing = await tx.getOptional(CallItemsSql.statusOf, <Object?>[id]);
      if (existing == null) {
        await tx.insert(Tables.callItems, <String, Object?>{
          CommonCols.id: id,
          ...row,
          CallItemsCols.wasDate: d.appointment.date,
          CallItemsCols.wasStartsMin: d.appointment.startsMin,
        });
        return;
      }
      if (existing[CallItemsCols.status] != 'closed') {
        await tx.update(Tables.callItems, id, row);
        return;
      }
    }
  }

  /// "Change choice" on a booking (specs/011 R8): its open call item closes as "Not needed", in the
  /// caller's write.
  static Future<void> closeForAbsenceBookingIn(
    DbTransaction tx,
    String absenceId,
    String appointmentId,
  ) async {
    final List<DbRow> open = await tx.getAll(CallItemsSql.openOfAbsenceBooking, <Object?>[
      absenceId,
      appointmentId,
    ]);
    for (final DbRow r in open) {
      await tx.update(Tables.callItems, r[CommonCols.id]! as String, <String, Object?>{
        CallItemsCols.status: 'closed',
        CallItemsCols.outcome: CallItemOutcome.notNeeded.value,
      });
    }
  }

  /// One mark for a patient's whole call (specs/011 US3), in one write: one attempt per open item
  /// (none for "Could not reach"), each item's outcome (told, wrong number and could not reach close
  /// it), one history row, and for "Wrong number" the patient's "Check phone" flag.
  Future<void> markGroup(CallGroup g, CallMark mark, {String? note}) =>
      db.writeTransaction((DbTransaction tx) async {
        final String n = (note ?? '').trim();
        final String at = clock.now().toUtc().toIso8601String();
        final CallItemOutcome outcome = switch (mark) {
          CallMark.told => CallItemOutcome.told,
          CallMark.noAnswer => CallItemOutcome.noAnswer,
          CallMark.wrongNumber => CallItemOutcome.wrongNumber,
          CallMark.couldNotReach => CallItemOutcome.couldNotReach,
        };
        final String? attempt = switch (mark) {
          CallMark.told => CallTryOutcome.told.value,
          CallMark.noAnswer => CallTryOutcome.noAnswer.value,
          CallMark.wrongNumber => CallTryOutcome.wrongNumber.value,
          CallMark.couldNotReach => null,
        };
        final List<String> touched = <String>[];
        for (final CallItem c in g.openItems) {
          final DbRow? now = await tx.getOptional(CallItemsSql.statusOf, <Object?>[c.id]);
          if (now == null ||
              now[CallItemsCols.status] == 'closed' ||
              (CallItemOutcome.fromWire(now[CallItemsCols.outcome])?.isFinal ?? false)) {
            continue;
          }
          if (attempt != null) {
            await tx.insert(Tables.reminderCalls, <String, Object?>{
              ReminderCallsCols.branchId: c.branchId,
              ReminderCallsCols.appointmentId: c.appointment.id,
              ReminderCallsCols.contactId: c.appointment.contactId,
              ReminderCallsCols.ruleKey: CallItem.ruleKey,
              ReminderCallsCols.callItemId: c.id,
              ReminderCallsCols.outcome: attempt,
              ReminderCallsCols.note: n.isEmpty ? null : n,
              ReminderCallsCols.calledAt: at,
              ReminderCallsCols.calledBy: identity.memberId,
            });
          }
          await tx.update(Tables.callItems, c.id, <String, Object?>{
            CallItemsCols.outcome: outcome.value,
            if (outcome.isFinal) CallItemsCols.status: 'closed',
          });
          touched.add(c.appointment.id);
        }
        if (touched.isEmpty) {
          return;
        }
        if (mark == CallMark.wrongNumber) {
          await _checkPhone(tx, g.contactId);
        }
        if (g.absenceId != null) {
          await tx.insertEvent(
            contactId: g.contactId,
            typeKey: EventKeys.absenceCallOutcome,
            data: <String, Object?>{
              'absence_id': g.absenceId,
              'outcome': outcome.value,
              'appointment_ids': touched,
            },
          );
        }
      });

  /// Puts the built-in "Check phone" flag on the patient (once the flag has synced to this PC).
  Future<void> _checkPhone(DbTransaction tx, String contactId) async {
    final String flagId = BuiltinFlags.checkPhoneIdOf(identity.orgId);
    if (await tx.getOptional(CallItemsSql.flag, <Object?>[flagId]) == null) {
      return;
    }
    final DbRow? link = await tx.getOptional(CallItemsSql.flagLink, <Object?>[contactId, flagId]);
    if (link == null) {
      await tx.insert(Tables.contactFlags, <String, Object?>{
        CommonCols.id: DeterministicId.of(identity.orgId, '$contactId|$flagId'),
        ContactFlagsCols.contactId: contactId,
        ContactFlagsCols.flagId: flagId,
      });
    } else if (link[CommonCols.deletedAt] != null) {
      await tx.update(Tables.contactFlags, link[CommonCols.id]! as String, <String, Object?>{
        CommonCols.deletedAt: null,
      });
    }
  }

  /// "Back today": the open call items of the doctor's day override close, in the caller's write.
  static Future<void> closeForSource(DbTransaction tx, String sourceId) async {
    final List<DbRow> open = await tx.getAll(CallItemsSql.openIdsOfSource, <Object?>[sourceId]);
    for (final DbRow r in open) {
      await tx.update(Tables.callItems, r[CommonCols.id]! as String, <String, Object?>{
        CallItemsCols.status: 'closed',
      });
    }
  }
}
