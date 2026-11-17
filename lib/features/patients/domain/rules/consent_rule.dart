import 'package:synapse/features/patients/domain/entities/channel_consent.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';

/// Consent belongs to the address (a phone or an email), not to the person.
abstract class ConsentRule {
  /// The addresses a patient can be reached on: primary phone, `phone2`, email, in that
  /// order, distinct. Emails are lower-cased; blank values are dropped.
  static List<String> addresses(PatientEntity patient) {
    final List<String> out = <String>[];
    for (final String? raw in <String?>[patient.phone, patient.phone2, patient.email]) {
      final String v = (raw ?? '').trim();
      if (v.isEmpty) {
        continue;
      }
      final String a = v.contains('@') ? v.toLowerCase() : v;
      if (!out.contains(a)) {
        out.add(a);
      }
    }
    return out;
  }

  /// Refused on any address of that channel → refused; else agreed if any; else unknown.
  static ConsentStatus effective(Iterable<ChannelConsent> rows, ConsentChannel channel) {
    bool agreed = false;
    for (final ChannelConsent r in rows) {
      if (r.channel != channel) {
        continue;
      }
      if (r.status == ConsentStatus.refused) {
        return ConsentStatus.refused;
      }
      if (r.status == ConsentStatus.agreed) {
        agreed = true;
      }
    }
    return agreed ? ConsentStatus.agreed : ConsentStatus.unknown;
  }
}
