import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/alerts/domain/alert_entity.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/report_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/domain/reports_repo.dart';
import 'package:synapse/features/reports/domain/specs/daily_summary.dart';

/// The owner's notice when a branch's day is closed (T055, research R9): once every drawer of a
/// branch has its closing for a day (closed here or brought by sync), the bell of a member who may
/// see reports says "The day closed at Main: net 12,400" and opens that day's summary. Each branch
/// and day is announced once on this PC (remembered across restarts); yesterday and today are
/// watched.
class SummaryAlertsBridge {
  SummaryAlertsBridge({
    required this.watchDaysClosed,
    required this.watchSummary,
    required this.seenNotices,
    required this.markSeen,
    required this.raise,
    required this.clock,
    required this.currency,
    required this.routeOf,
  });

  final WatchDaysClosedUsecase watchDaysClosed;
  final WatchDailySummaryUsecase watchSummary;
  final SeenNoticesUsecase seenNotices;
  final MarkNoticesSeenUsecase markSeen;
  final Future<void> Function(AlertEntity alert) raise;
  final ClockService clock;

  /// The clinic's currency code, read when a notice is made.
  final String Function() currency;

  /// The summary page of a branch's day.
  final String Function(String day, String branchId) routeOf;

  StreamSubscription<Either<Failure, List<DayClosed>>>? _sub;
  Set<String> _seen = <String>{};
  final Set<String> _working = <String>{};

  /// The owner and members with `reports.view` get the notice.
  static bool mayHear(CurrentMember? m) =>
      m != null && (m.roleKey == RoleKey.owner || m.can(Permission.reportsView));

  /// Call when the unlocked member changes. A member who may not see reports stops the watch.
  Future<void> setMember(CurrentMember? member) async {
    await _sub?.cancel();
    _sub = null;
    if (!mayHear(member)) {
      return;
    }
    _seen = (await seenNotices(params: const NoParams())).getOrElse(() => <String>{});
    final DateTime today = ClinicTime.at(clock.now(), ClinicTime.clinicZone).date;
    final String since = ReportPeriod.day(DateTime(today.year, today.month, today.day - 1));
    _sub = watchDaysClosed(params: since).listen((Either<Failure, List<DayClosed>> r) {
      r.fold((_) {}, (List<DayClosed> days) {
        for (final DayClosed d in days) {
          if (!_seen.contains(d.key) && _working.add(d.key)) {
            unawaited(_announce(d));
          }
        }
      });
    }, onError: (_) {});
  }

  Future<void> _announce(DayClosed d) async {
    final Either<Failure, DailySummaryData> r = await watchSummary(
      params: ReportFilter(
        period: ReportPeriod(preset: ReportPeriodPreset.custom, fromDay: d.day, toDay: d.day),
        branchId: d.branchId,
      ),
    ).first;
    await r.fold((_) async => _working.remove(d.key), (DailySummaryData s) async {
      _seen.add(d.key);
      await markSeen(params: <String>{d.key});
      await raise(
        AlertEntity(
          id: 'day_closed:${d.key}',
          titleKey: ReportStrings.dayClosedAlert,
          titleArgs: <String>[
            d.branch.text ?? d.branch.en ?? d.branch.ar ?? '',
            '${MoneyFormat.amount(Money(s.current.netMinor, CurrencyCode.of(currency())))} ${currency()}',
          ],
          bodyKey: ReportStrings.dayClosedAlertHint,
          createdAt: clock.now(),
          route: routeOf(d.day, d.branchId),
        ),
      );
    });
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    _sub = null;
  }
}
