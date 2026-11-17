import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/patients/domain/entities/timeline_entry.dart';
import 'package:synapse/features/patients/domain/repo/timeline_repo.dart';

class TimelinePageParams {
  const TimelinePageParams({
    required this.patientId,
    required this.groups,
    this.withAudit = false,
    this.cursor,
  });

  final String patientId;
  final Set<TimelineGroup> groups;

  /// Only readers with `admin.view_audit_log` get the edit rows.
  final bool withAudit;
  final TimelineCursor? cursor;
}

class LoadTimelinePageUsecase extends MainUsecase<TimelinePage, TimelinePageParams> {
  const LoadTimelinePageUsecase({required this.repo});

  final TimelineRepo repo;

  @override
  Future<Either<Failure, TimelinePage>> call({required TimelinePageParams params}) => repo.page(
    patientId: params.patientId,
    groups: params.groups,
    withAudit: params.withAudit,
    cursor: params.cursor,
  );
}
