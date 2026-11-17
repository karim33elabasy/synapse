import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/patients/data/datasources/main_timeline_datasource.dart';
import 'package:synapse/features/patients/domain/entities/timeline_entry.dart';
import 'package:synapse/features/patients/domain/repo/timeline_repo.dart';

class TimelineRepoImpl with RepoExecutor implements TimelineRepo {
  const TimelineRepoImpl({required this.datasource});

  final MainTimelineDatasource datasource;

  @override
  Future<Either<Failure, TimelinePage>> page({
    required String patientId,
    required Set<TimelineGroup> groups,
    required bool withAudit,
    TimelineCursor? cursor,
  }) => execute(
    () =>
        datasource.page(patientId: patientId, groups: groups, withAudit: withAudit, cursor: cursor),
  );
}
