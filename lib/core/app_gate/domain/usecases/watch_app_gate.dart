import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/app_gate/domain/app_gate_repository.dart';
import 'package:synapse/core/app_gate/domain/app_semver.dart';
import 'package:synapse/core/app_gate/domain/entities/app_lease.dart';
import 'package:synapse/core/app_gate/domain/entities/gate_state.dart';
import 'package:synapse/core/app_gate/domain/gate_rule.dart';
import 'package:synapse/core/app_gate/domain/usecases/app_gate_usecases.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/domain/trusted_clock.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

/// Names of the dismissed notices ([AppGateRepository.readMark]).
abstract final class GateMarks {
  static const String update = 'update';
  static const String offline = 'offline';

  /// Set once a lease was ever kept on this PC: from then on the legacy grace never applies.
  static const String everLeased = 'ever_leased';
}

/// The gate as every window sees it, live: recomputed when a gate note changes (here or in another copy of the app),
/// every [ticks] event (one minute) and on every [recheck] event (a server contact, an unlock).
///
/// It also keeps the remembered block: noted the first time the lease says this build is below the minimum in force,
/// lifted only by [GateRule.liftsBlock]. A read error keeps the last good state.
class WatchAppGateUsecase extends StreamUsecase<GateState, NoParams> {
  const WatchAppGateUsecase({
    required this.repo,
    required this.verifier,
    required this.clock,
    required this.registration,
    required this.version,
    required this.platform,
    required this.ticks,
    required this.recheck,
  });

  final AppGateRepository repo;
  final LeaseVerifier verifier;
  final TrustedClock clock;
  final GateRegistration? Function() registration;
  final String version;
  final String platform;
  final Stream<Object?> ticks;
  final Stream<Object?> recheck;

  @override
  Stream<Either<Failure, GateState>> call({required NoParams params}) {
    return Stream<Either<Failure, GateState>>.multi((
      StreamController<Either<Failure, GateState>> out,
    ) {
      final List<StreamSubscription<Object?>> subs = <StreamSubscription<Object?>>[];
      String? lastRaw;
      AppLease? lastLease;
      bool busy = false;
      bool again = false;
      bool closed = false;

      Future<AppLease?> leaseOf(String? raw) async {
        if (raw == null) {
          return null;
        }
        if (raw != lastRaw) {
          lastRaw = raw;
          lastLease = await verifier.verify(raw);
        }
        return lastLease;
      }

      Future<void> recompute() async {
        if (closed) {
          return;
        }
        if (busy) {
          again = true;
          return;
        }
        busy = true;
        try {
          do {
            again = false;
            final GateState s = await _build(leaseOf);
            if (!closed) {
              out.add(Right<Failure, GateState>(s));
            }
          } while (again && !closed);
        } on Object catch (e, st) {
          if (!closed) {
            out.add(
              Left<Failure, GateState>(
                StorageFailure(errorMessage: e.runtimeType.toString(), errorTrace: '$st'),
              ),
            );
          }
        } finally {
          busy = false;
        }
      }

      subs
        ..add(repo.watchChanges().listen((Either<Failure, Unit> _) => unawaited(recompute())))
        ..add(ticks.listen((Object? _) => unawaited(recompute())))
        ..add(recheck.listen((Object? _) => unawaited(recompute())));
      unawaited(recompute());
      out.onCancel = () async {
        closed = true;
        for (final StreamSubscription<Object?> s in subs) {
          await s.cancel();
        }
      };
    });
  }

  Future<GateState> _build(Future<AppLease?> Function(String? raw) leaseOf) async {
    final DateTime now = clock.now();
    final GateRegistration? reg = registration();
    AppLease? lease = await leaseOf((await repo.readLease()).getOrElse(() => null));
    // A lease for another PC or clinic (a copied database) counts as none.
    if (lease != null &&
        (reg == null || lease.deviceId != reg.deviceId || lease.orgId != reg.orgId)) {
      lease = null;
    }
    if (lease != null &&
        (await repo.readMark(GateMarks.everLeased)).getOrElse(() => null) == null) {
      await repo.writeMark(GateMarks.everLeased, '1');
    }
    BlockedBuild? blocked = (await repo.readBlocked()).getOrElse(() => null);
    if (blocked != null &&
        GateRule.liftsBlock(
          blocked,
          version: version,
          lease: lease,
          platform: platform,
          now: now,
        )) {
      await repo.writeBlocked(null);
      blocked = null;
    }
    if (blocked == null && lease != null) {
      final String min = lease.minFor(platform, now);
      if (AppSemver.isBelow(version, min)) {
        blocked = BlockedBuild(version: version, required: min, at: now);
        await repo.writeBlocked(blocked);
      }
    }
    final bool ever = (await repo.readMark(GateMarks.everLeased)).getOrElse(() => null) != null;
    final GateState state = GateRule.evaluate(
      GateInputs(
        version: version,
        platform: platform,
        registered: reg != null,
        now: now,
        lease: lease,
        blocked: blocked,
        clockSetBack: clock.clockLooksWrong,
        runSinceContact: Duration(milliseconds: clock.runMs),
        legacyContact: ever ? null : clock.serverSeenAt,
      ),
    );
    final String day = _day(now);
    final String? update = (await repo.readMark(GateMarks.update)).getOrElse(() => null);
    final String? offline = (await repo.readMark(GateMarks.offline)).getOrElse(() => null);
    return state.copyWith(
      updateNoticeHidden: update == '${lease?.latestVersion}|$day',
      offlineNoticeHidden: offline == day,
      today: day,
    );
  }

  static String _day(DateTime t) {
    final DateTime l = t.toLocal();
    return '${l.year.toString().padLeft(4, '0')}-${l.month.toString().padLeft(2, '0')}-'
        '${l.day.toString().padLeft(2, '0')}';
  }
}
