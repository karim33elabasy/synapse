import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/repo/idle_lock_repo.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

class WatchIdleLockMinutesUsecase extends StreamUsecase<int, NoParams> {
  const WatchIdleLockMinutesUsecase({required this.repo});

  final IdleLockRepo repo;

  @override
  Stream<Either<Failure, int>> call({required NoParams params}) => repo.watchIdleLockMinutes();
}
