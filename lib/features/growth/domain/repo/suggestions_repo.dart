import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/growth/domain/entities/suggestion.dart';
import 'package:synapse/features/growth/domain/entities/weekly_report.dart';

/// The suggestions and the weekly reports (specs/019 US6, US7), on this PC.
abstract class SuggestionsRepo {
  /// The suggestions that hold now (FR-034 to FR-039), unmarked, ordered by money at stake; `weak_ad` only when
  /// [money]. Again whenever their rows change.
  Stream<Either<Failure, List<Suggestion>>> watchSuggestions({required bool money});

  /// The suggestions as of this moment (a button re-checks its rule, FR-037, FR-042), marked ones included.
  Future<Either<Failure, List<Suggestion>>> suggestionsNow({required bool money});

  /// Marks a suggestion Done or Not now for 14 days (FR-039); written offline.
  Future<Either<Failure, Unit>> mark(SuggestionRule rule, String subjectKey, {required bool done});

  /// Makes reception's call tasks for the people still matching [rule] now, one open task per person and
  /// suggestion (FR-037); the number made (0 when everyone already has one).
  Future<Either<Failure, int>> makeCallTasks(SuggestionRule rule, {required bool money});

  /// The weekly reports on this PC, newest first (the last 52 weeks; reports.money_ads).
  Stream<Either<Failure, List<WeeklyReport>>> watchWeeklyReports();

  /// One weekly report (null when this PC does not hold it).
  Stream<Either<Failure, WeeklyReport?>> watchWeeklyReport(DateTime weekStart);
}
