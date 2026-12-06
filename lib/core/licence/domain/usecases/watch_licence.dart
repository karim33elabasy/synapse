import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/domain/clinic_day.dart';
import 'package:synapse/core/licence/domain/entities/licence_contact.dart';
import 'package:synapse/core/licence/domain/entities/licence_period.dart';
import 'package:synapse/core/licence/domain/entities/licence_result.dart';
import 'package:synapse/core/licence/domain/entities/licence_strip.dart';
import 'package:synapse/core/licence/domain/entities/licence_view.dart';
import 'package:synapse/core/licence/domain/licence_repository.dart';
import 'package:synapse/core/licence/domain/licence_rule.dart';
import 'package:synapse/core/licence/domain/licence_strip_rule.dart';
import 'package:synapse/core/licence/domain/offline_rule.dart';
import 'package:synapse/core/licence/domain/trusted_clock.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

/// The licence as the app sees it, live. Recomputed when the rows or the contact change, every
/// [ticks] event (one minute in the app), and on every [recheck] event (a PC unlock, a member
/// switch, a server contact). A read error keeps the last good view, or [LicenceView.open].
class WatchLicence extends StreamUsecase<LicenceView, NoParams> {
  const WatchLicence({
    required this.repo,
    required this.clock,
    required this.zone,
    required this.dayChangeHour,
    required this.canManageClinic,
    required this.ticks,
    required this.recheck,
    this.offlineByGate = _no,
  });

  static bool _no() => false;

  /// True when the app's version gate holds a signed lease and so owns the offline rule (migration
  /// 20270512010000): the owner's offline period, its notices and its lock replace the fixed 14-day read-only
  /// rule and its strip here.
  final bool Function() offlineByGate;

  final LicenceRepository repo;
  final TrustedClock clock;
  final String Function() zone;
  final int Function() dayChangeHour;
  final bool Function() canManageClinic;
  final Stream<Object?> ticks;
  final Stream<Object?> recheck;

  @override
  Stream<Either<Failure, LicenceView>> call({required NoParams params}) {
    return Stream<Either<Failure, LicenceView>>.multi((
      StreamController<Either<Failure, LicenceView>> out,
    ) {
      final List<StreamSubscription<Object?>> subs = <StreamSubscription<Object?>>[];
      List<LicencePeriod>? periods;
      LicenceContact contact = LicenceContact.builtIn;
      LicenceView last = const LicenceView.open();
      bool loaded = false;
      bool busy = false;
      bool again = false;
      bool closed = false;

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
            if (!loaded) {
              await clock.load();
              loaded = true;
            }
            final List<LicencePeriod>? rows = periods;
            if (rows == null) {
              continue;
            }
            last = await _build(rows, contact);
            if (!closed) {
              out.add(Right<Failure, LicenceView>(last));
            }
          } while (again && !closed);
        } on Object catch (e, s) {
          if (!closed) {
            out.add(
              Left<Failure, LicenceView>(
                StorageFailure(errorMessage: e.runtimeType.toString(), errorTrace: '$s'),
              ),
            );
            out.add(Right<Failure, LicenceView>(last));
          }
        } finally {
          busy = false;
        }
      }

      subs
        ..add(
          repo.watchPeriods().listen((Either<Failure, List<LicencePeriod>> r) {
            r.fold(
              (Failure f) {
                if (closed) {
                  return;
                }
                out
                  ..add(Left<Failure, LicenceView>(f))
                  ..add(Right<Failure, LicenceView>(last));
              },
              (List<LicencePeriod> rows) {
                periods = rows;
                unawaited(recompute());
              },
            );
          }),
        )
        ..add(
          repo.watchContact().listen((Either<Failure, LicenceContact> r) {
            r.fold((Failure _) => contact = LicenceContact.builtIn, (LicenceContact c) {
              contact = c;
              unawaited(recompute());
            });
          }),
        )
        ..add(ticks.listen((Object? _) => unawaited(recompute())))
        ..add(recheck.listen((Object? _) => unawaited(recompute())));

      out.onCancel = () async {
        closed = true;
        for (final StreamSubscription<Object?> s in subs) {
          await s.cancel();
        }
      };
    });
  }

  Future<LicenceView> _build(List<LicencePeriod> rows, LicenceContact contact) async {
    final String tz = zone();
    final int hour = dayChangeHour();
    final DateTime now = clock.now();
    final DateTime today = ClinicDay.of(now, tz, hour);
    final LicenceResult rule = LicenceRule.evaluate(
      rows,
      today,
      createdDay: (LicencePeriod p) => ClinicDay.of(p.createdAt, tz, hour),
    );
    final int offlineDays = offlineByGate()
        ? 0
        : clock.offlineDays(today, clinicDay: (DateTime t) => ClinicDay.of(t, tz, hour));
    DateTime? firstOver = (await repo.readOfflineOverDay()).getOrElse(() => null);
    if (offlineDays > OfflineRule.limitDays && firstOver == null) {
      firstOver = today;
      await repo.writeOfflineOverDay(today);
    }
    final bool offlineReadOnly = OfflineRule.readOnly(offlineDays, firstOver, today);
    final LicenceView base = LicenceView(
      rule: rule,
      offlineDays: offlineDays,
      offlineReadOnly: offlineReadOnly,
      clockLooksWrong: clock.clockLooksWrong,
      strip: const NoStrip(),
      period: _latest(rows, rule),
      contact: contact,
      serverSeenAt: clock.serverSeenAt,
    );
    return base.copyWith(strip: LicenceStripRule.pick(base, canManageClinic: canManageClinic()));
  }

  /// The row that decides the state, for the Licence page.
  static LicencePeriod? _latest(List<LicencePeriod> rows, LicenceResult rule) {
    LicencePeriod? best;
    for (final LicencePeriod p in rows) {
      if (rule.endsOn != null && p.endsOn != rule.endsOn) {
        continue;
      }
      if (best == null || p.createdAt.isAfter(best.createdAt)) {
        best = p;
      }
    }
    return best;
  }
}
