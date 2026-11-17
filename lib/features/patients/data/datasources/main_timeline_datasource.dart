import 'package:synapse/features/patients/domain/entities/timeline_entry.dart';

/// Where a patient's history comes from. Implementations throw; the repository maps
/// failures.
abstract class MainTimelineDatasource {
  Future<TimelinePage> page({
    required String patientId,
    required Set<TimelineGroup> groups,
    required bool withAudit,
    TimelineCursor? cursor,
  });
}
