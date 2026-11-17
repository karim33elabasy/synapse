import 'package:synapse/features/desk/data/local_desk_datasource.dart';
import 'package:synapse/features/desk/domain/desk_repository.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/desk/domain/next_in.dart';

class DeskRepositoryImpl implements DeskRepository {
  const DeskRepositoryImpl(this._local);

  final LocalDeskDatasource _local;

  @override
  Stream<DeskSnapshot> watch(String branchId, DateTime date) => _local.watch(branchId, date);

  @override
  Future<NextInResult> applyNextIn(NextInPlan plan) => _local.applyNextIn(plan);

  @override
  Future<NextInResult> out(String doctorId, String expectedTicketId) =>
      _local.out(doctorId, expectedTicketId);

  @override
  Future<bool> undo(String token) => _local.undo(token);
}
