import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/patients/data/datasources/person_crm_datasource.dart';
import 'package:synapse/features/patients/domain/entities/lead_fold.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';
import 'package:synapse/features/patients/domain/entities/phone_person.dart';
import 'package:synapse/features/patients/domain/repo/person_crm_repo.dart';

class PersonCrmRepoImpl with RepoExecutor implements PersonCrmRepo {
  const PersonCrmRepoImpl({required this.datasource});

  final PersonCrmDatasource datasource;

  @override
  Future<Either<Failure, Unit>> setStage({
    required String contactId,
    required String? stage,
    String? reason,
    String? note,
  }) => execute(() async {
    await datasource.setStage(contactId: contactId, stage: stage, reason: reason, note: note);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> setPhoneOwner({
    required String contactId,
    required String phone,
    required bool changedHands,
    PhoneRelation? oldRelation,
  }) => execute(() async {
    await datasource.setPhoneOwner(
      contactId: contactId,
      phone: phone,
      mode: changedHands ? 'changed_hands' : 'family',
      oldRelation: changedHands ? null : oldRelation,
    );
    return unit;
  });

  @override
  Stream<Either<Failure, List<PhonePerson>>> watchPhonePeople(String phoneE164) =>
      executeStream(() => datasource.watchPhonePeople(phoneE164));

  @override
  Stream<Either<Failure, List<DuplicatePair>>> watchDuplicates() =>
      executeStream(datasource.watchDuplicates);

  @override
  Future<Either<Failure, Unit>> setRelation({
    required String contactId,
    required PhoneRelation? relation,
  }) => execute(() async {
    await datasource.setRelation(contactId: contactId, relation: relation);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> setPreferred({required String contactId, required bool second}) =>
      execute(() async {
        await datasource.setPreferred(contactId: contactId, second: second);
        return unit;
      });

  @override
  Future<Either<Failure, List<LeadFold>>> leadFolds(String patientId) =>
      execute(() => datasource.leadFolds(patientId));

  @override
  Future<Either<Failure, Unit>> unlinkLead({required String mergeId, required String reason}) =>
      execute(() async {
        await datasource.unlinkLead(mergeId: mergeId, reason: reason);
        return unit;
      });
}
