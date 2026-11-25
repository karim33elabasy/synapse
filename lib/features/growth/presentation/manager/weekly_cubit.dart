import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/growth/data/local_weekly_datasource.dart';
import 'package:synapse/features/growth/domain/entities/growth_alert.dart';
import 'package:synapse/features/growth/domain/entities/suggestion.dart';
import 'package:synapse/features/growth/domain/entities/weekly_report.dart';
import 'package:synapse/features/growth/domain/usecases/dashboard_usecases.dart';
import 'package:synapse/features/growth/domain/usecases/suggestion_usecases.dart';

class WeeklyListState extends Equatable {
  const WeeklyListState({this.reports, this.failure});

  /// Null while the first answer is on its way.
  final List<WeeklyReport>? reports;
  final Failure? failure;

  @override
  List<Object?> get props => <Object?>[reports, failure];
}

/// The weekly reports list (specs/019 T039): the last 52 weeks on this PC, newest first.
class WeeklyListCubit extends Cubit<WeeklyListState> {
  WeeklyListCubit({required this.watch}) : super(const WeeklyListState());

  final WatchWeeklyReportsUsecase watch;
  StreamSubscription<Either<Failure, List<WeeklyReport>>>? _sub;

  void start() {
    _sub ??= watch().listen((Either<Failure, List<WeeklyReport>> r) {
      if (!isClosed) {
        emit(
          r.fold(
            (Failure f) => WeeklyListState(failure: f),
            (List<WeeklyReport> l) => WeeklyListState(reports: l),
          ),
        );
      }
    });
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}

class WeeklyReportState extends Equatable {
  const WeeklyReportState({this.report, this.loaded = false, this.failure});

  final WeeklyReport? report;

  /// The first answer came (a null [report] then means this PC does not hold that week).
  final bool loaded;
  final Failure? failure;

  @override
  List<Object?> get props => <Object?>[report, loaded, failure];
}

/// One weekly report (T039): frozen figures, its late entries as they are recounted; opening it closes the
/// owner's notice of that week (its `weekly_ready` alert is hidden, FR-043). A suggestion's button re-checks its rule
/// first (FR-042).
class WeeklyReportCubit extends Cubit<WeeklyReportState> {
  WeeklyReportCubit({
    required this.weekStart,
    required this.watch,
    required this.recheck,
    required this.makeCalls,
    this.watchAlerts,
    this.hideAlert,
  }) : super(const WeeklyReportState());

  final DateTime weekStart;
  final WatchWeeklyReportUsecase watch;
  final RecheckSuggestionUsecase recheck;
  final MakeSuggestionCallsUsecase makeCalls;
  final WatchGrowthAlertsUsecase? watchAlerts;
  final HideGrowthAlertUsecase? hideAlert;
  StreamSubscription<Either<Failure, WeeklyReport?>>? _sub;

  void start() {
    _sub ??= watch(weekStart).listen((Either<Failure, WeeklyReport?> r) {
      if (!isClosed) {
        emit(
          r.fold(
            (Failure f) => WeeklyReportState(loaded: true, failure: f),
            (WeeklyReport? w) => WeeklyReportState(report: w, loaded: true),
          ),
        );
      }
    });
    unawaited(_closeNotice());
  }

  /// Hides the open `weekly_ready` alert of this week, so the bell line and the notice go away.
  Future<void> _closeNotice() async {
    final WatchGrowthAlertsUsecase? w = watchAlerts;
    final HideGrowthAlertUsecase? h = hideAlert;
    if (w == null || h == null) {
      return;
    }
    final Either<Failure, List<GrowthAlert>> r = await w().first;
    final String week = LocalWeeklyDatasource.iso(weekStart);
    for (final GrowthAlert a in r.getOrElse(() => const <GrowthAlert>[])) {
      if (a.kind == GrowthAlertKind.weeklyReady && a.subjectKey == week && a.closedAt == null) {
        await h(a);
      }
    }
  }

  /// The suggestion as it stands now, or null: "No longer needed".
  Future<Suggestion?> now(Suggestion s) async =>
      (await recheck(s.rule, subjectKey: s.subjectKey)).getOrElse(() => null);

  Future<Either<Failure, int>> calls(Suggestion s) => makeCalls(s);

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
