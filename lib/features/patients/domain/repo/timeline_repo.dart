import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/patients/domain/entities/timeline_entry.dart';

/// A patient's history, newest first, a page at a time.
abstract class TimelineRepo {
  Future<Either<Failure, TimelinePage>> page({
    required String patientId,
    required Set<TimelineGroup> groups,
    required bool withAudit,
    TimelineCursor? cursor,
  });
}
