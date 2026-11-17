import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/policy_resolver.dart';

/// What happens to lower levels when a higher level is set.
enum ApplyDown {
  none,
  all,
  choose;

  String get wire => name;
}

/// Reads the booking policy rows and changes them through the server (online only).
abstract class PolicyRepository {
  /// The live stored rows.
  Stream<List<PolicyRow>> watchRows();

  /// The settings in force for [doctorId] at [branchId].
  Stream<BookingSettings> watchFor({required String? branchId, required String doctorId});

  /// Sets [value] at one level (`null` = follow the level above). Returns how many rows changed.
  Future<Either<Failure, int>> set({
    required PolicyLevel level,
    String? branchId,
    String? departmentId,
    String? doctorId,
    required PolicyKey key,
    required Object? value,
    ApplyDown applyDown = ApplyDown.none,
    List<String>? applyIds,
  });

  /// Sets [value] at the branch level in every one of [branchIds] at once (all or none).
  /// Returns how many rows changed.
  Future<Either<Failure, int>> setForBranches({
    required List<String> branchIds,
    required PolicyKey key,
    required Object? value,
    ApplyDown applyDown = ApplyDown.none,
  });
}
