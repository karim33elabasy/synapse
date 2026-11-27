import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/patients/domain/entities/merge_preview.dart';
import 'package:synapse/features/patients/domain/entities/merge_request.dart';
import 'package:synapse/features/patients/domain/repo/merge_repo.dart';
import 'package:synapse/features/patients/domain/rules/merge_rule.dart';

class PreviewMergeParams {
  const PreviewMergeParams({required this.a, required this.b});
  final String a;
  final String b;
}

/// Reads both patients and what a merge would do. Writes nothing.
class PreviewMergeUsecase extends MainUsecase<MergePreview, PreviewMergeParams> {
  const PreviewMergeUsecase({required this.repo});
  final MergeRepo repo;
  @override
  Future<Either<Failure, MergePreview>> call({required PreviewMergeParams params}) async {
    if (params.a == params.b) {
      return const Left<Failure, MergePreview>(
        ValidationFailure(field: 'merge', messageKey: PatientsStrings.mergeSame),
      );
    }
    return repo.preview(a: params.a, b: params.b);
  }
}

class MergePatientsParams {
  const MergePatientsParams({
    required this.a,
    required this.b,
    required this.choices,
    this.reason,
    required this.deviceTs,
  });
  final String a;
  final String b;

  /// For each differing field, which side's value wins.
  final Map<String, MergeSide> choices;
  final String? reason;
  final DateTime deviceTs;
}

/// Folds one patient into the other. The same pair always gets the same merge id, so a
/// repeat on this or another device is one merge, not two.
class MergePatientsUsecase extends MainUsecase<Unit, MergePatientsParams> {
  const MergePatientsUsecase({required this.repo});

  /// The shortest reason accepted; the server checks the same (`merge_contacts`).
  static const int minReasonLength = 3;
  final MergeRepo repo;
  @override
  Future<Either<Failure, Unit>> call({required MergePatientsParams params}) async {
    if (params.a == params.b) {
      return const Left<Failure, Unit>(
        ValidationFailure(field: 'merge', messageKey: PatientsStrings.mergeSame),
      );
    }
    // A reason is required and goes into the audit row (Constitution V, review A item 15).
    final String reason = params.reason?.trim() ?? '';
    if (reason.length < minReasonLength) {
      return const Left<Failure, Unit>(
        ValidationFailure(field: 'reason', messageKey: PatientsStrings.mergeReasonNeeded),
      );
    }
    return repo.merge(
      request: MergeRequest(
        id: DeterministicId.global(MergeRule.mergeKey(params.a, params.b)),
        a: params.a,
        b: params.b,
        choices: params.choices,
        reason: reason,
        deviceTs: params.deviceTs,
      ),
    );
  }
}
