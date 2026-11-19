import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/guide/domain/today_entities.dart';
import 'package:synapse/features/guide/domain/today_repo.dart';

class WatchTodayScreenUsecase extends StreamUsecase<TodayData, NoParams> {
  const WatchTodayScreenUsecase({required this.repo});
  final TodayRepo repo;

  @override
  Stream<Either<Failure, TodayData>> call({required NoParams params}) => repo.watchToday();
}
