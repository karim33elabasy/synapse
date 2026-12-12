import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/features/patients/domain/entities/lead_fold.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';
import 'package:synapse/features/patients/domain/entities/phone_person.dart';
import 'package:synapse/features/patients/domain/repo/person_crm_repo.dart';

/// The person model's actions on one profile. State: true while a call is running. Each action answers the
/// failure, or null when it went through.
class PersonCrmCubit extends Cubit<bool> {
  PersonCrmCubit({required this.repo}) : super(false);

  final PersonCrmRepo repo;

  Future<Failure?> _run(Future<Either<Failure, Unit>> Function() call) async {
    emit(true);
    final Either<Failure, Unit> r = await call();
    if (!isClosed) {
      emit(false);
    }
    return r.fold((Failure f) => f, (_) => null);
  }

  /// "Not interested" needs a reason ([JourneyLostReason] value).
  Future<Failure?> markLost(String contactId, {required String reason, String? note}) =>
      _run(() => repo.setStage(contactId: contactId, stage: 'lost', reason: reason, note: note));

  Future<Failure?> markContacted(String contactId) =>
      _run(() => repo.setStage(contactId: contactId, stage: 'contacted'));

  Future<Failure?> clearManual(String contactId) =>
      _run(() => repo.setStage(contactId: contactId, stage: null));

  Future<Failure?> makeOwner(
    String contactId,
    String phone, {
    required bool changedHands,
    PhoneRelation? oldRelation,
  }) => _run(
    () => repo.setPhoneOwner(
      contactId: contactId,
      phone: phone,
      changedHands: changedHands,
      oldRelation: oldRelation,
    ),
  );

  Future<Failure?> setRelation(String contactId, PhoneRelation? relation) =>
      _run(() => repo.setRelation(contactId: contactId, relation: relation));

  /// The conversations folded into this patient that can be undone; empty when none or offline.
  Future<List<LeadFold>> leadFolds(String patientId) async {
    final Either<Failure, List<LeadFold>> r = await repo.leadFolds(patientId);
    return r.fold((_) => const <LeadFold>[], (List<LeadFold> l) => l);
  }

  /// Undo a fold made in error; [reason] is kept in the audit log.
  Future<Failure?> unlinkLead(String mergeId, {required String reason}) =>
      _run(() => repo.unlinkLead(mergeId: mergeId, reason: reason));

  Future<Failure?> setPreferred(String contactId, {required bool second}) =>
      _run(() => repo.setPreferred(contactId: contactId, second: second));
}

/// Everyone on one number, the primary owner first.
class PhonePeopleCubit extends StreamCubit<List<PhonePerson>> {
  PhonePeopleCubit({required this.repo});

  final PersonCrmRepo repo;
  String? _phone;

  void watch(String phoneE164) {
    if (_phone == phoneE164) {
      return;
    }
    _phone = phoneE164;
    listenTo(repo.watchPhonePeople(phoneE164));
  }
}

/// Possible duplicates of the clinic (same number, names that can be one person).
class DuplicatesCubit extends StreamCubit<List<DuplicatePair>> {
  DuplicatesCubit({required this.repo});

  final PersonCrmRepo repo;

  void watch() => listenTo(repo.watchDuplicates());

  /// "Not the same person: family": the newer record is reached through the number as a relative (reception can
  /// say more on the profile), and the pair leaves the list.
  Future<void> notSame(String newerId) =>
      repo.setRelation(contactId: newerId, relation: PhoneRelation.relative);
}
