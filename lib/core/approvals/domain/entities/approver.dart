import 'package:synapse/core/auth/domain/entities/role_limits.dart';

/// A member who may be asked to decide a request: their role's permissions and limits, and the
/// PIN hash this PC holds for them. The hash never leaves the domain layer's checks.
class Approver {
  const Approver({
    required this.id,
    required this.name,
    required this.permissions,
    required this.limits,
    this.pinHash,
  });

  final String id;
  final String name;
  final Set<String> permissions;
  final RoleLimits limits;
  final String? pinHash;
}
