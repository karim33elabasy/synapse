import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/guide/domain/today_entities.dart';

abstract class TodayRepo {
  Stream<Either<Failure, TodayData>> watchToday();
}
