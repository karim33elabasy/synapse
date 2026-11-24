import 'package:synapse/core/utils/deterministic_id.dart';

/// The tags every clinic has from the start. They began as patient flags (`seed_patient_flags`)
/// and were copied into `tags` keeping their ids (`copy_flags_to_tags`, specs/016), so their ids
/// are the same on the server and on every PC: `_uuid_v5(org || 'flag' || key)`.
abstract final class BuiltinTags {
  /// "Check phone": "Wrong number" on a call puts it on the patient (specs/011 US3).
  static const String checkPhone = 'check_phone';

  static String idOf(String orgId, String key) => DeterministicId.global('${orgId}flag$key');

  static String checkPhoneIdOf(String orgId) => idOf(orgId, checkPhone);

  /// The built-in key of tag [id] in [orgId]; null for the clinic's own tags.
  static String? keyOf(String orgId, String id) => id == checkPhoneIdOf(orgId) ? checkPhone : null;
}
