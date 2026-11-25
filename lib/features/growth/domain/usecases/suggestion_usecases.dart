import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/growth/domain/entities/suggestion.dart';
import 'package:synapse/features/growth/domain/entities/weekly_report.dart';
import 'package:synapse/features/growth/domain/repo/suggestions_repo.dart';

bool _growth(CurrentMember? m) =>
    (m?.can(Permission.reportsGrowth) ?? false) || (m?.can(Permission.reportsMoneyAds) ?? false);
bool _money(CurrentMember? m) => m?.can(Permission.reportsMoneyAds) ?? false;

/// Marks and call tasks go through merge_row's routes, which ask for reports.growth (and reports.money_ads for the
/// weak ad).
bool _canAct(CurrentMember? m, SuggestionRule rule) =>
    (m?.can(Permission.reportsGrowth) ?? false) && (rule != SuggestionRule.weakAd || _money(m));

Stream<Either<Failure, T>> _fail<T>(Failure f) =>
    Stream<Either<Failure, T>>.value(Left<Failure, T>(f));

/// The suggestions on the dashboard (T036; reports.growth). The weak-ad suggestion is worked out only for
/// reports.money_ads (FR-003), never merely hidden.
class WatchSuggestionsUsecase {
  const WatchSuggestionsUsecase({required this.repo, required this.member});

  final SuggestionsRepo repo;
  final CurrentMember? Function() member;

  Stream<Either<Failure, List<Suggestion>>> call() {
    final CurrentMember? m = member();
    if (!_growth(m)) {
      return _fail<List<Suggestion>>(const NotAllowedFailure());
    }
    return repo.watchSuggestions(money: _money(m));
  }
}

/// Whether a suggestion still holds now (a weekly report's button re-checks its rule, FR-042): the same rule (and,
/// when it has one, the same subject), marked or not.
class RecheckSuggestionUsecase {
  const RecheckSuggestionUsecase({required this.repo, required this.member});

  final SuggestionsRepo repo;
  final CurrentMember? Function() member;

  Future<Either<Failure, Suggestion?>> call(SuggestionRule rule, {String subjectKey = ''}) async {
    final CurrentMember? m = member();
    if (!_growth(m)) {
      return const Left<Failure, Suggestion?>(NotAllowedFailure());
    }
    return (await repo.suggestionsNow(money: _money(m))).map((List<Suggestion> now) {
      for (final Suggestion s in now) {
        if (s.rule == rule && (subjectKey.isEmpty || s.subjectKey == subjectKey)) {
          return s;
        }
      }
      return null;
    });
  }
}

/// Done / Not now (FR-039): hides the suggestion for 14 days, kept with who and when.
class MarkSuggestionUsecase {
  const MarkSuggestionUsecase({required this.repo, required this.member});

  final SuggestionsRepo repo;
  final CurrentMember? Function() member;

  Future<Either<Failure, Unit>> call(Suggestion s, {required bool done}) async {
    if (!_canAct(member(), s.rule)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.mark(s.rule, s.subjectKey, done: done);
  }
}

/// "Make call tasks" (FR-037): one reception call task per person still matching the rule, never a second open one
/// for the same person and suggestion. Asked once with the count by the screen before it is called.
class MakeSuggestionCallsUsecase {
  const MakeSuggestionCallsUsecase({required this.repo, required this.member});

  final SuggestionsRepo repo;
  final CurrentMember? Function() member;

  Future<Either<Failure, int>> call(Suggestion s) async {
    final CurrentMember? m = member();
    if (!_canAct(m, s.rule) || s.button != SuggestionButton.makeCallTasks) {
      return const Left<Failure, int>(NotAllowedFailure());
    }
    return repo.makeCallTasks(s.rule, money: _money(m));
  }
}

/// The weekly reports (T039; reports.money_ads only, FR-003).
class WatchWeeklyReportsUsecase {
  const WatchWeeklyReportsUsecase({required this.repo, required this.member});

  final SuggestionsRepo repo;
  final CurrentMember? Function() member;

  Stream<Either<Failure, List<WeeklyReport>>> call() => _money(member())
      ? repo.watchWeeklyReports()
      : _fail<List<WeeklyReport>>(const NotAllowedFailure());
}

/// One weekly report (T039; reports.money_ads only).
class WatchWeeklyReportUsecase {
  const WatchWeeklyReportUsecase({required this.repo, required this.member});

  final SuggestionsRepo repo;
  final CurrentMember? Function() member;

  Stream<Either<Failure, WeeklyReport?>> call(DateTime weekStart) => _money(member())
      ? repo.watchWeeklyReport(weekStart)
      : _fail<WeeklyReport?>(const NotAllowedFailure());
}
