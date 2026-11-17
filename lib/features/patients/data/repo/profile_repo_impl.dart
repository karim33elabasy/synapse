import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/patients/data/datasources/main_profile_datasource.dart';
import 'package:synapse/features/patients/domain/entities/alert_kind.dart';
import 'package:synapse/features/patients/domain/entities/channel_consent.dart';
import 'package:synapse/features/patients/domain/entities/patient_alert.dart';
import 'package:synapse/features/patients/domain/entities/patient_flag.dart';
import 'package:synapse/features/patients/domain/entities/payer.dart';
import 'package:synapse/features/patients/domain/repo/profile_repo.dart';

class ProfileRepoImpl with RepoExecutor implements ProfileRepo {
  const ProfileRepoImpl({required this.datasource});

  final MainProfileDatasource datasource;

  @override
  Stream<Either<Failure, List<PatientAlert>>> watchAlerts({required String contactId}) =>
      executeStream(() => datasource.watchAlerts(contactId: contactId));

  @override
  Stream<Either<Failure, Payer?>> watchPayer({required String contactId}) =>
      executeStream(() => datasource.watchPayer(contactId: contactId));

  @override
  Stream<Either<Failure, List<Payer>>> watchPayers() =>
      executeStream(() => datasource.watchPayers());

  @override
  Stream<Either<Failure, List<PatientFlag>>> watchFlagCatalogue() =>
      executeStream(() => datasource.watchFlagCatalogue());

  @override
  Stream<Either<Failure, List<ContactFlag>>> watchFlagsOf({required String contactId}) =>
      executeStream(() => datasource.watchFlagsOf(contactId: contactId));

  @override
  Stream<Either<Failure, List<ChannelConsent>>> watchConsents({required String contactId}) =>
      executeStream(() => datasource.watchConsents(contactId: contactId));

  @override
  Future<Either<Failure, PatientAlert>> addAlert({
    required String contactId,
    required AlertKind kind,
    required String text,
    DateTime? recheckOn,
  }) => execute(
    () => datasource.addAlert(contactId: contactId, kind: kind, text: text, recheckOn: recheckOn),
  );

  @override
  Future<Either<Failure, PatientAlert>> editAlert({
    required String alertId,
    required String text,
    DateTime? recheckOn,
  }) => execute(() => datasource.editAlert(alertId: alertId, text: text, recheckOn: recheckOn));

  @override
  Future<Either<Failure, Unit>> removeAlert({required String alertId}) => execute(() async {
    await datasource.removeAlert(alertId: alertId);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> setPayer({
    required String contactId,
    String? payerId,
    String? memberNo,
  }) => execute(() async {
    await datasource.setPayer(contactId: contactId, payerId: payerId, memberNo: memberNo);
    return unit;
  });

  @override
  Stream<Either<Failure, List<Payer>>> watchAllPayers() =>
      executeStream(() => datasource.watchAllPayers());

  @override
  Stream<Either<Failure, List<PatientFlag>>> watchAllFlags() =>
      executeStream(() => datasource.watchAllFlags());

  @override
  Future<Either<Failure, Payer>> savePayer({
    String? id,
    required PayerKind kind,
    required String name,
    Map<String, String> nameI18n = const <String, String>{},
    bool isActive = true,
  }) => execute(
    () => datasource.savePayer(
      id: id,
      kind: kind,
      name: name,
      nameI18n: nameI18n,
      isActive: isActive,
    ),
  );

  @override
  Future<Either<Failure, PatientFlag>> saveFlag({
    String? id,
    required String name,
    Map<String, String> nameI18n = const <String, String>{},
    int colorIndex = 0,
    bool isActive = true,
    int sort = 0,
  }) => execute(
    () => datasource.saveFlag(
      id: id,
      name: name,
      nameI18n: nameI18n,
      colorIndex: colorIndex,
      isActive: isActive,
      sort: sort,
    ),
  );

  @override
  Future<Either<Failure, int>> payerUse(String id) => execute(() => datasource.payerUse(id));

  @override
  Future<Either<Failure, int>> flagUse(String id) => execute(() => datasource.flagUse(id));

  @override
  Future<Either<Failure, Unit>> toggleFlag({
    required String contactId,
    required String flagId,
    required bool on,
  }) => execute(() async {
    await datasource.toggleFlag(contactId: contactId, flagId: flagId, on: on);
    return unit;
  });

  @override
  Future<Either<Failure, ChannelConsent>> setConsent({
    required String contactId,
    required ConsentChannel channel,
    required String address,
    required ConsentStatus status,
    required ConsentSource source,
  }) => execute(
    () => datasource.setConsent(
      contactId: contactId,
      channel: channel,
      address: address,
      status: status,
      source: source,
    ),
  );

  @override
  Future<Either<Failure, Unit>> joinFamily({
    required String patientId,
    required String relativeId,
    String? role,
  }) => execute(() async {
    await datasource.joinFamily(patientId: patientId, relativeId: relativeId, role: role);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> leaveFamily({required String patientId}) => execute(() async {
    await datasource.leaveFamily(patientId: patientId);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> setGuardian({
    required String patientId,
    String? guardianContactId,
    String? name,
    String? phoneE164,
    String? relation,
  }) => execute(() async {
    await datasource.setGuardian(
      patientId: patientId,
      guardianContactId: guardianContactId,
      name: name,
      phoneE164: phoneE164,
      relation: relation,
    );
    return unit;
  });
}
