import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/data/licence_local_datasource.dart';
import 'package:synapse/core/licence/domain/entities/licence_contact.dart';
import 'package:synapse/core/licence/domain/entities/licence_period.dart';
import 'package:synapse/core/licence/domain/licence_repository.dart';
import 'package:synapse/core/licence/domain/trusted_clock.dart';

class LicenceRepositoryImpl implements LicenceRepository {
  const LicenceRepositoryImpl({required this.local});

  final LicenceLocalDatasource local;

  static Failure _fail(Object e, StackTrace s) =>
      StorageFailure(errorMessage: e.runtimeType.toString(), errorTrace: '$s');

  /// A read error becomes a [Left] value on the stream. (`handleError` would drop it: its
  /// return value is ignored, so listeners never heard about the failure.)
  static StreamTransformer<Either<Failure, T>, Either<Failure, T>> _asLeft<T>() =>
      StreamTransformer<Either<Failure, T>, Either<Failure, T>>.fromHandlers(
        handleError: (Object e, StackTrace s, EventSink<Either<Failure, T>> sink) =>
            sink.add(Left<Failure, T>(_fail(e, s))),
      );

  @override
  LicenceClockStore get clockStore => local;

  @override
  Stream<Either<Failure, List<LicencePeriod>>> watchPeriods() {
    return local
        .watchPeriods()
        .map<Either<Failure, List<LicencePeriod>>>(Right.new)
        .transform(_asLeft<List<LicencePeriod>>());
  }

  @override
  Stream<Either<Failure, LicenceContact>> watchContact() {
    return local
        .watchContact()
        .map<Either<Failure, LicenceContact>>(Right.new)
        .transform(_asLeft<LicenceContact>());
  }

  Future<Either<Failure, T>> _run<T>(Future<T> Function() body) async {
    try {
      return Right<Failure, T>(await body());
    } on Object catch (e, s) {
      return Left<Failure, T>(_fail(e, s));
    }
  }

  @override
  Future<Either<Failure, DateTime?>> readOfflineOverDay() =>
      _run(() => local.readDay(LicenceLocalDatasource.keyOfflineOverDay));

  @override
  Future<Either<Failure, Unit>> writeOfflineOverDay(DateTime? day) => _run(() async {
    await local.writeDay(LicenceLocalDatasource.keyOfflineOverDay, day);
    return unit;
  });

  @override
  Future<Either<Failure, DateTime?>> readReminded(String memberId) =>
      _run(() => local.readDay('${LicenceLocalDatasource.keyRemindedPrefix}$memberId'));

  @override
  Future<Either<Failure, Unit>> writeReminded(String memberId, DateTime day) => _run(() async {
    await local.writeDay('${LicenceLocalDatasource.keyRemindedPrefix}$memberId', day);
    return unit;
  });
}
