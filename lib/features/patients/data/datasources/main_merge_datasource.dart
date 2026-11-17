import 'package:synapse/features/patients/domain/entities/merge_preview.dart';
import 'package:synapse/features/patients/domain/entities/merge_request.dart';

/// Where merging comes from. Implementations throw; the repository maps failures.
abstract class MainMergeDatasource {
  Future<MergePreview> preview({required String a, required String b});
  Future<void> merge({required MergeRequest request});
}
