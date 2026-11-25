import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/alerts/domain/alert_entity.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/growth/domain/entities/growth_alert.dart';
import 'package:synapse/features/growth/domain/usecases/dashboard_usecases.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_alert_text.dart';

/// The bell for the Growth alerts (specs/019 T034, FR-028): each alert the server opened for the member's audiences
/// becomes one bell line (and the Windows notice) on this PC, opening its place. Only alerts opened in the last
/// [freshDays] days are told, each once per session, so a first sync never floods the bell; the PC's own findings
/// ("checked on this PC") are never told, and a hidden alert is not shown.
class GrowthAlertsBridge {
  GrowthAlertsBridge({
    required this.watchAlerts,
    required this.raise,
    required this.clock,
    required this.currency,
  });

  final WatchGrowthAlertsUsecase watchAlerts;
  final Future<void> Function(AlertEntity alert) raise;
  final ClockService clock;

  /// The clinic's currency now (for an ad alert's spend).
  final String Function() currency;

  static const int freshDays = 2;

  StreamSubscription<Either<Failure, List<GrowthAlert>>>? _sub;
  final Set<String> _told = <String>{};

  /// Call when the unlocked member changes; a null member stops listening.
  Future<void> setMember(CurrentMember? member) async {
    await _stop();
    if (member == null) {
      return;
    }
    _sub = watchAlerts().listen((Either<Failure, List<GrowthAlert>> r) => r.fold((_) {}, _handle));
  }

  void _handle(List<GrowthAlert> alerts) {
    final DateTime now = clock.now();
    final DateTime cut = DateTime(now.year, now.month, now.day - freshDays);
    for (final GrowthAlert a in alerts) {
      if (a.checkedHere || a.openedDay.isBefore(cut) || !_told.add(a.id)) {
        continue;
      }
      unawaited(raise(alertFor(a, now, currency())));
    }
  }

  static AlertEntity alertFor(GrowthAlert a, DateTime now, String currency) {
    final (String key, List<String> args) = GrowthAlertText.sentenceKey(a, currency);
    return AlertEntity(
      id: 'growth_alert:${a.id}',
      titleKey: GrowthStrings.alertNotice,
      bodyKey: key,
      bodyArgs: args,
      createdAt: now,
      route: GrowthAlertText.route(a),
    );
  }

  Future<void> _stop() async {
    await _sub?.cancel();
    _sub = null;
    _told.clear();
  }

  Future<void> dispose() => _stop();
}
