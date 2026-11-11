import 'package:synapse/core/auth/current_identity.dart';

/// Fixed stand-in used until sign-in exists (slice 002). Data written under it
/// is test data and is cleared at the first sign-in.
class TemporaryIdentity implements CurrentIdentity {
  const TemporaryIdentity();

  @override
  String get orgId => '00000000-0000-4000-8000-000000000001';

  @override
  String get branchId => '00000000-0000-4000-8000-000000000002';

  @override
  String get branchCode => 'LOC';

  @override
  String get memberId => '00000000-0000-4000-8000-000000000003';

  @override
  String get deviceId => '00000000-0000-4000-8000-000000000004';

  @override
  String get deviceCode => 'A';
}
