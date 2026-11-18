import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/room_signals_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/core/usecases/combine_latest.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/desk/data/local_desk_datasource.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/doctors/data/models/schedule_model.dart';
import 'package:synapse/features/room/data/room_sql.dart';
import 'package:synapse/features/room/domain/room_repository.dart';
import 'package:synapse/features/room/domain/room_view.dart';

class RoomRepositoryImpl implements RoomRepository {
  const RoomRepositoryImpl({
    required this.db,
    required this.desk,
    required this.identity,
    required this.clock,
    this.policy,
  });

  final AppDatabase db;

  /// The desk's snapshot queries, filtered to one doctor here.
  final LocalDeskDatasource desk;
  final CurrentIdentity identity;
  final ClockService clock;

  /// The doctor's booking policy: the room lists the next patients by the same `queue_rule` as
  /// the Desk and the Queue tab. Without it the room uses the default order.
  final PolicyRepository? policy;

  @override
  Stream<RoomView> watch(String doctorId, String branchId, DateTime date) {
    final PolicyRepository? p = policy;
    if (p == null) {
      return desk.watch(branchId, date).map((DeskSnapshot s) => roomView(s, doctorId));
    }
    return combineLatest2(
      desk.watch(branchId, date),
      p.watchFor(branchId: branchId, doctorId: doctorId),
      (DeskSnapshot s, BookingSettings b) => roomView(s, doctorId, rule: b.queueRule),
    );
  }

  @override
  Future<void> setReady(String doctorId, String branchId) {
    final DateTime now = clock.now();
    final String day = ScheduleModel.formatDate(ClinicTime.at(now, ClinicTime.clinicZone).date);
    final String stamp = now.toUtc().toIso8601String();
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? row = await tx.getOptional(RoomSql.signalOfDay, <Object?>[
        doctorId,
        branchId,
        day,
      ]);
      if (row == null) {
        await tx.insert(Tables.roomSignals, <String, Object?>{
          RoomSignalsCols.branchId: branchId,
          RoomSignalsCols.doctorId: doctorId,
          RoomSignalsCols.date: day,
          RoomSignalsCols.readyAt: stamp,
          RoomSignalsCols.readyBy: identity.memberId,
        });
        return;
      }
      final String? ready = row['ready_at'] as String?;
      final String? cleared = row['cleared_at'] as String?;
      final bool alreadyReady = ready != null && (cleared == null || cleared.compareTo(ready) < 0);
      if (alreadyReady) {
        return;
      }
      await tx.update(Tables.roomSignals, row['id']! as String, <String, Object?>{
        RoomSignalsCols.readyAt: stamp,
        RoomSignalsCols.readyBy: identity.memberId,
      });
    });
  }
}
