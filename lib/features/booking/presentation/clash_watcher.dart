import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/alerts/domain/alert_entity.dart';
import 'package:synapse/core/alerts/domain/alerts_usecases.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/booking/domain/rules/booking_rules.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';

/// Raises one alert per time clash between two PCs (specs/004 T061). Started with the clinic
/// rules watcher; each clash is raised once.
class ClashWatcher {
  ClashWatcher({
    required this.identity,
    required this.clock,
    required this.watchClashesUsecase,
    required this.raiseAlertUsecase,
  });

  final CurrentIdentity identity;
  final ClockService clock;
  final WatchClashesUsecase watchClashesUsecase;
  final RaiseAlertUsecase raiseAlertUsecase;

  final Set<String> _raised = <String>{};
  StreamSubscription<Either<Failure, List<Clash>>>? _sub;
  Timer? _timer;
  String? _watching;

  /// Watches now and re-checks every ten minutes: a PC registered after start begins watching,
  /// and a new clinic day moves the two-week window.
  void start() {
    _timer ??= Timer.periodic(const Duration(minutes: 10), (_) => _ensure());
    _ensure();
  }

  void _ensure() {
    final String branchId;
    try {
      branchId = identity.branchId;
    } on Object {
      return; // An unregistered PC has no branch yet.
    }
    final DateTime today = ClinicTime.at(clock.now(), ClinicTime.clinicZone).date;
    final String key = '$branchId@$today';
    if (key == _watching) {
      return;
    }
    _watching = key;
    unawaited(_sub?.cancel());
    _sub = watchClashesUsecase(params: (branchId: branchId, today: today)).listen(_raise);
  }

  void _raise(Either<Failure, List<Clash>> r) {
    r.fold((_) {}, (List<Clash> clashes) {
      for (final Clash c in clashes) {
        final List<String> ids = <String>[c.a.id, c.b.id]..sort();
        final String id = 'clash:${ids.first}:${ids.last}';
        if (_raised.add(id)) {
          unawaited(
            raiseAlertUsecase(
              params: AlertEntity(
                id: id,
                titleKey: BookingStrings.clashAlertTitle,
                bodyKey: BookingStrings.clashAlertHint,
                createdAt: clock.now(),
              ),
            ),
          );
        }
      }
    });
  }

  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    _watching = null;
    await _sub?.cancel();
    _sub = null;
  }
}
