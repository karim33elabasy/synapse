import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/today/domain/entities/today_entities.dart';

abstract class TodayRepo {
  Stream<Either<Failure, TodayData>> watchToday();
  Stream<Either<Failure, Set<String>>> watchSteps();
  Future<Either<Failure, void>> markStep(String id, String state);
}
