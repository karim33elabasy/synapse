import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/app_gate/data/app_gate_local_datasource.dart';
import 'package:synapse/core/app_gate/data/app_gate_remote.dart';
import 'package:synapse/core/app_gate/domain/app_gate_repository.dart';
import 'package:synapse/core/app_gate/domain/entities/gate_state.dart';
import 'package:synapse/core/app_gate/domain/install_source.dart';
import 'package:synapse/core/failure/failure.dart';

class AppGateRepositoryImpl implements AppGateRepository {
  const AppGateRepositoryImpl({required this.local, this.remote});

  final AppGateLocalDatasource local;

  /// Null in a build without the server (the gate then only reads what it holds).
  final AppGateRemote? remote;

  static Failure _fail(Object e, StackTrace s) =>
      StorageFailure(errorMessage: e.runtimeType.toString(), errorTrace: '$s');

  Future<Either<Failure, T>> _run<T>(Future<T> Function() body) async {
    try {
      return Right<Failure, T>(await body());
    } on Object catch (e, s) {
      return Left<Failure, T>(_fail(e, s));
    }
  }

  @override
  Future<Either<Failure, String?>> readLease() =>
      _run(() => local.read(AppGateLocalDatasource.keyLease));

  @override
  Future<Either<Failure, Unit>> writeLease(String raw) => _run(() async {
    await local.write(AppGateLocalDatasource.keyLease, raw);
    return unit;
  });

  @override
  Future<Either<Failure, BlockedBuild?>> readBlocked() => _run(local.readBlocked);

  @override
  Future<Either<Failure, Unit>> writeBlocked(BlockedBuild? blocked) => _run(() async {
    await local.writeBlocked(blocked);
    return unit;
  });

  @override
  Future<Either<Failure, String?>> readMark(String name) =>
      _run(() => local.read('${AppGateLocalDatasource.markPrefix}$name'));

  @override
  Future<Either<Failure, Unit>> writeMark(String name, String value) => _run(() async {
    await local.write('${AppGateLocalDatasource.markPrefix}$name', value);
    return unit;
  });

  @override
  Stream<Either<Failure, Unit>> watchChanges() => local
      .watch()
      .map<Either<Failure, Unit>>((void _) => const Right<Failure, Unit>(unit))
      .transform(
        StreamTransformer<Either<Failure, Unit>, Either<Failure, Unit>>.fromHandlers(
          handleError: (Object e, StackTrace s, EventSink<Either<Failure, Unit>> sink) =>
              sink.add(Left<Failure, Unit>(_fail(e, s))),
        ),
      );

  @override
  Future<Either<Failure, String>> fetchLease({
    required String deviceId,
    required String version,
    required String platform,
    InstallEvidence install = InstallEvidence.unknown,
  }) {
    final AppGateRemote? r = remote;
    if (r == null) {
      return Future<Either<Failure, String>>.value(const Left<Failure, String>(NotFoundFailure()));
    }
    return _run(
      () =>
          r.fetchLease(deviceId: deviceId, version: version, platform: platform, install: install),
    );
  }
}
