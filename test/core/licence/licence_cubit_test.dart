import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/domain/entities/licence_contact.dart';
import 'package:synapse/core/licence/domain/entities/licence_result.dart';
import 'package:synapse/core/licence/domain/entities/licence_state.dart';
import 'package:synapse/core/licence/domain/entities/licence_strip.dart';
import 'package:synapse/core/licence/domain/entities/licence_view.dart';
import 'package:synapse/core/licence/presentation/licence_cubit.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

class _Watch extends StreamUsecase<LicenceView, NoParams> {
  _Watch(this.controller);
  final StreamController<Either<Failure, LicenceView>> controller;
  @override
  Stream<Either<Failure, LicenceView>> call({required NoParams params}) => controller.stream;
}

class _Tick extends MainUsecase<Unit, NoParams> {
  int calls = 0;
  @override
  Future<Either<Failure, Unit>> call({required NoParams params}) async {
    calls++;
    return const Right<Failure, Unit>(unit);
  }
}

LicenceView _expired() => const LicenceView(
  rule: LicenceResult(
    state: LicenceState.expired,
    endsOn: null,
    graceUntil: null,
    daysLeft: null,
    canWrite: false,
    canPrint: true,
    canExport: true,
    pendingStatus: null,
    hasRow: true,
  ),
  offlineDays: 0,
  offlineReadOnly: false,
  clockLooksWrong: false,
  strip: NoStrip(),
  period: null,
  contact: LicenceContact.builtIn,
);

void main() {
  test('starts open, shows an expired view, and a read error keeps it', () async {
    final StreamController<Either<Failure, LicenceView>> c =
        StreamController<Either<Failure, LicenceView>>();
    final LicenceCubit cubit = LicenceCubit(watch: _Watch(c), tick: _Tick())..start();
    expect(cubit.state.canWrite, isTrue);

    c.add(Right<Failure, LicenceView>(_expired()));
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.canWrite, isFalse);
    expect(cubit.state.state, LicenceState.expired);

    c.add(const Left<Failure, LicenceView>(StorageFailure()));
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.state, LicenceState.expired);

    await cubit.close();
    await c.close();
  });

  test('saves the clock every minute and on request', () async {
    final StreamController<Either<Failure, LicenceView>> c =
        StreamController<Either<Failure, LicenceView>>();
    final _Tick tick = _Tick();
    final LicenceCubit cubit = LicenceCubit(
      watch: _Watch(c),
      tick: tick,
      persistEvery: const Duration(milliseconds: 20),
    )..start();
    await Future<void>.delayed(const Duration(milliseconds: 70));
    expect(tick.calls, greaterThanOrEqualTo(2));
    final int before = tick.calls;
    await cubit.saveClock();
    expect(tick.calls, before + 1);
    await cubit.close();
    await c.close();
  });
}
