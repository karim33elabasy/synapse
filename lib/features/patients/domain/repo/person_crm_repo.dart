import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/patients/domain/entities/lead_fold.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';
import 'package:synapse/features/patients/domain/entities/phone_person.dart';

/// The person model's actions (specs/031): the stage by hand and the owner of a number (online, audited), who is
/// on a number, possible duplicates, a relation to a number's owner and the preferred number (on this PC).
abstract class PersonCrmRepo {
  Future<Either<Failure, Unit>> setStage({
    required String contactId,
    required String? stage,
    String? reason,
    String? note,
  });

  Future<Either<Failure, Unit>> setPhoneOwner({
    required String contactId,
    required String phone,
    required bool changedHands,
    PhoneRelation? oldRelation,
  });

  Stream<Either<Failure, List<PhonePerson>>> watchPhonePeople(String phoneE164);

  Stream<Either<Failure, List<DuplicatePair>>> watchDuplicates();

  Future<Either<Failure, Unit>> setRelation({
    required String contactId,
    required PhoneRelation? relation,
  });

  Future<Either<Failure, Unit>> setPreferred({required String contactId, required bool second});

  /// Online. The conversations folded into [patientId] that can still be undone.
  Future<Either<Failure, List<LeadFold>>> leadFolds(String patientId);

  /// Online, audited (`patients.merge`): undoes a fold made in error; the lead and its conversation return.
  Future<Either<Failure, Unit>> unlinkLead({required String mergeId, required String reason});
}
