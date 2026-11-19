import 'package:synapse/core/utils/deterministic_id.dart';

/// The patient flags every clinic has from the start (`seed_patient_flags` on the server). Their
/// ids are the same on the server and on every PC: `_uuid_v5(org || 'flag' || key)`.
abstract final class BuiltinFlags {
  /// "Check phone": "Wrong number" on a call puts it on the patient (specs/011 US3).
  static const String checkPhone = 'check_phone';

  static String idOf(String orgId, String key) => DeterministicId.global('${orgId}flag$key');

  static String checkPhoneIdOf(String orgId) => idOf(orgId, checkPhone);
}
