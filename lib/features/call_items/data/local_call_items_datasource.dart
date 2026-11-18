import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/staff_tasks_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/usecases/combine_latest.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/call_items/data/call_items_sql.dart';
import 'package:synapse/features/call_items/domain/call_item.dart';
import 'package:synapse/features/doctor_day/data/local_doctor_day_datasource.dart';

/// Call items in local SQLite. Every write is synced through `merge_row` (appointments.manage).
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
