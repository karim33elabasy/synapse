import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/setup/domain/staff_readiness.dart';

/// "Ready" or "Not signed in yet" for every member: online from the server, offline the last copy
/// with its time ("last checked 10:42").
class WatchStaffReadinessUsecase extends StreamUsecase<StaffReadiness, NoParams> {
  const WatchStaffReadinessUsecase({required this.repo});

  final StaffReadinessRepo repo;

  @override
  Stream<Either<Failure, StaffReadiness>> call({required NoParams params}) => repo.watch();
}
