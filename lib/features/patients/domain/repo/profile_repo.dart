import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/patients/domain/entities/alert_kind.dart';
import 'package:synapse/features/patients/domain/entities/channel_consent.dart';
import 'package:synapse/features/patients/domain/entities/patient_alert.dart';
import 'package:synapse/features/patients/domain/entities/patient_flag.dart';
import 'package:synapse/features/patients/domain/entities/payer.dart';

/// Alerts, payer, flags and consents of a patient profile.
abstract class ProfileRepo {
  Stream<Either<Failure, List<PatientAlert>>> watchAlerts({required String contactId});
  Stream<Either<Failure, Payer?>> watchPayer({required String contactId});
  Stream<Either<Failure, List<Payer>>> watchPayers();
  Stream<Either<Failure, List<PatientFlag>>> watchFlagCatalogue();
  Stream<Either<Failure, List<ContactFlag>>> watchFlagsOf({required String contactId});
  Stream<Either<Failure, List<ChannelConsent>>> watchConsents({required String contactId});

  Stream<Either<Failure, List<Payer>>> watchAllPayers();
  Stream<Either<Failure, List<PatientFlag>>> watchAllFlags();
  Future<Either<Failure, Payer>> savePayer({
    String? id,
    required PayerKind kind,
    required String name,
    Map<String, String> nameI18n,
    bool isActive,
  });
  Future<Either<Failure, PatientFlag>> saveFlag({
    String? id,
    required String name,
    Map<String, String> nameI18n,
    int colorIndex,
    bool isActive,
    int sort,
  });
  Future<Either<Failure, int>> payerUse(String id);
  Future<Either<Failure, int>> flagUse(String id);

  Future<Either<Failure, PatientAlert>> addAlert({
    required String contactId,
    required AlertKind kind,
    required String text,
    DateTime? recheckOn,
  });
  Future<Either<Failure, PatientAlert>> editAlert({
    required String alertId,
    required String text,
    DateTime? recheckOn,
  });
  Future<Either<Failure, Unit>> removeAlert({required String alertId});
  Future<Either<Failure, Unit>> setPayer({
    required String contactId,
    String? payerId,
    String? memberNo,
  });
  Future<Either<Failure, Unit>> toggleFlag({
    required String contactId,
    required String flagId,
    required bool on,
  });
  Future<Either<Failure, ChannelConsent>> setConsent({
    required String contactId,
    required ConsentChannel channel,
    required String address,
    required ConsentStatus status,
    required ConsentSource source,
  });

  Future<Either<Failure, Unit>> joinFamily({
    required String patientId,
    required String relativeId,
    String? role,
  });
  Future<Either<Failure, Unit>> leaveFamily({required String patientId});
  Future<Either<Failure, Unit>> setGuardian({
    required String patientId,
    String? guardianContactId,
    String? name,
    String? phoneE164,
    String? relation,
  });
}
