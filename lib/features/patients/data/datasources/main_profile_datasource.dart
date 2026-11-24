import 'package:synapse/features/patients/domain/entities/alert_kind.dart';
import 'package:synapse/features/patients/domain/entities/channel_consent.dart';
import 'package:synapse/features/patients/domain/entities/patient_alert.dart';
import 'package:synapse/features/patients/domain/entities/payer.dart';

/// Where the profile extras (alerts, payer, consents) come from. Implementations
/// throw; the repository maps failures.
abstract class MainProfileDatasource {
  Stream<List<PatientAlert>> watchAlerts({required String contactId});
  Stream<Payer?> watchPayer({required String contactId});
  Stream<List<Payer>> watchPayers();
  Stream<List<ChannelConsent>> watchConsents({required String contactId});

  Future<PatientAlert> addAlert({
    required String contactId,
    required AlertKind kind,
    required String text,
    DateTime? recheckOn,
  });
  Future<PatientAlert> editAlert({
    required String alertId,
    required String text,
    DateTime? recheckOn,
  });
  Future<void> removeAlert({required String alertId});

  /// [payerId] null clears the payer.
  Future<void> setPayer({required String contactId, String? payerId, String? memberNo});

  Stream<List<Payer>> watchAllPayers();

  /// Creates a payer ([id] null) or edits one. Returns the saved row.
  Future<Payer> savePayer({
    String? id,
    required PayerKind kind,
    required String name,
    Map<String, String> nameI18n = const <String, String>{},
    bool isActive = true,
  });

  /// How many patients use payer [id].
  Future<int> payerUse(String id);

  /// Upsert the consent of [address] on [channel] and log the change.
  Future<ChannelConsent> setConsent({
    required String contactId,
    required ConsentChannel channel,
    required String address,
    required ConsentStatus status,
    required ConsentSource source,
  });

  /// Puts [patientId] in the same family as [relativeId] (rule: `a.familyId ?? b.familyId ?? a.id`).
  Future<void> joinFamily({required String patientId, required String relativeId, String? role});
  Future<void> leaveFamily({required String patientId});
  Future<void> setGuardian({
    required String patientId,
    String? guardianContactId,
    String? name,
    String? phoneE164,
    String? relation,
  });
}
