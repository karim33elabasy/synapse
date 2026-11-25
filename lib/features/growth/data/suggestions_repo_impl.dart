import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/growth/data/local_growth_datasource.dart';
import 'package:synapse/features/growth/data/local_suggestions_datasource.dart';
import 'package:synapse/features/growth/data/local_weekly_datasource.dart';
import 'package:synapse/features/growth/domain/entities/growth_settings.dart';
import 'package:synapse/features/growth/domain/entities/suggestion.dart';
import 'package:synapse/features/growth/domain/entities/weekly_report.dart';
import 'package:synapse/features/growth/domain/repo/suggestions_repo.dart';
import 'package:synapse/features/growth/domain/rules/suggestion_rules.dart';

class SuggestionsRepoImpl with RepoExecutor implements SuggestionsRepo {
  SuggestionsRepoImpl({required this.local, required this.weekly, required this.identity});

  final LocalSuggestionsDatasource local;
  final LocalWeeklyDatasource weekly;
  final CurrentIdentity identity;

  LocalGrowthDatasource get _growth => local.growth;

  Future<List<Suggestion>> _now({required bool money, required bool includeMarked}) async {
    final GrowthClinic c = await _growth.clinic();
    final GrowthSettings s = await _growth.settings();
    return GrowthSuggestionRules.evaluate(
      await local.facts(c, s),
      now: _growth.clock.now().toUtc(),
      t: <String, num>{...GrowthSettings.defaults, ...s.thresholds},
      money: money,
      testDigits: c.testDigits,
      includeMarked: includeMarked,
    );
  }

  @override
  Stream<Either<Failure, List<Suggestion>>> watchSuggestions({required bool money}) =>
      executeStream(
        () => local.watchChanges().asyncMap((_) => _now(money: money, includeMarked: false)),
      );

  @override
  Future<Either<Failure, List<Suggestion>>> suggestionsNow({required bool money}) =>
      execute(() => _now(money: money, includeMarked: true));

  @override
  Future<Either<Failure, Unit>> mark(
    SuggestionRule rule,
    String subjectKey, {
    required bool done,
  }) => execute(() => local.mark(rule, subjectKey, done: done).then((_) => unit));

  @override
  Future<Either<Failure, int>> makeCallTasks(SuggestionRule rule, {required bool money}) =>
      execute(() async {
        // Only the people still matching the rule at the press (FR-037).
        final List<Suggestion> now = await _now(money: money, includeMarked: true);
        final List<String> people = <String>[
          for (final Suggestion s in now)
            if (s.rule == rule && s.button == SuggestionButton.makeCallTasks) ...s.contactIds,
        ];
        return people.isEmpty ? 0 : local.makeCalls(rule, people, orgId: identity.orgId);
      });

  @override
  Stream<Either<Failure, List<WeeklyReport>>> watchWeeklyReports() =>
      executeStream(weekly.watchList);

  @override
  Stream<Either<Failure, WeeklyReport?>> watchWeeklyReport(DateTime weekStart) =>
      executeStream(() => weekly.watchOne(weekStart));
}
