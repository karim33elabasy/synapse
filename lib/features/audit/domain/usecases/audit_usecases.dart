import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/audit/data/audit_local.dart';
import 'package:synapse/features/audit/domain/audit_entry.dart';

/// Streams one page of the audit log. Needs `admin.view_audit_log`.
class WatchAuditUsecase extends StreamUsecase<List<AuditEntry>, AuditFilter> with RepoExecutor {
  const WatchAuditUsecase({required this.local, required this.member});

  final AuditLocal local;
  final CurrentMember? Function() member;

  @override
  Stream<Either<Failure, List<AuditEntry>>> call({required AuditFilter params}) {
    final CurrentMember? m = member();
    if (m == null || !m.can(Permission.adminViewAuditLog)) {
      return Stream<Either<Failure, List<AuditEntry>>>.value(
        const Left<Failure, List<AuditEntry>>(NotAllowedFailure()),
      );
    }
    return executeStream(() => local.watch(params));
  }
}

/// Members for the "Who" filter.
class ListAuditMembersUsecase {
  const ListAuditMembersUsecase({required this.local});

  final AuditLocal local;

  Future<List<({String id, String name})>> call() => local.members();
}
