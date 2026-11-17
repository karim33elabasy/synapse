import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/patients/domain/entities/merge_preview.dart';
import 'package:synapse/features/patients/domain/entities/merge_request.dart';

/// Folding one duplicate patient into another.
abstract class MergeRepo {
  /// Reads both patients, what differs, what blocks the merge and what each holds.
  Future<Either<Failure, MergePreview>> preview({required String a, required String b});

  /// Records the merge and applies the chosen fields. The server moves the history.
  Future<Either<Failure, Unit>> merge({required MergeRequest request});
}
