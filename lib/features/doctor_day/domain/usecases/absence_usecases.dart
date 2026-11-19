import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/domain/repo/absence_repo.dart';
import 'package:synapse/features/doctor_day/domain/rules/absence_rules.dart';

/// What the absence form saves, by whom and on which clinic day.
class RecordAbsenceParams {
  const RecordAbsenceParams({required this.member, required this.draft, required this.clinicToday});

  final CurrentMember? member;
  final AbsenceDraft draft;
  final DateTime clinicToday;
}

/// Records an absence (specs/011 US1): needs `doctors.absence`, and the draft must pass
/// [AbsenceRules] (the server checks the same).
class RecordAbsenceUsecase
    extends MainUsecase<({String absenceId, int affected}), RecordAbsenceParams> {
  const RecordAbsenceUsecase({required this.repo});

  final AbsenceRepo repo;

  @override
  Future<Either<Failure, ({String absenceId, int affected})>> call({
    required RecordAbsenceParams params,
  }) async {
    final CurrentMember? m = params.member;
    if (m == null || !m.can(Permission.doctorsAbsence)) {
      return const Left<Failure, ({String absenceId, int affected})>(NotAllowedFailure());
    }
    if (AbsenceRules.validate(params.draft, params.clinicToday).isNotEmpty ||
        params.draft.dayBranchIds.isEmpty) {
      return const Left<Failure, ({String absenceId, int affected})>(
        ValidationFailure(field: 'absence', messageKey: 'errors.required'),
      );
    }
    return repo.record(params.draft);
  }
}

class WatchAbsenceUsecase extends StreamUsecase<AbsenceEntity?, String> {
  const WatchAbsenceUsecase({required this.repo});

  final AbsenceRepo repo;

  @override
  Stream<Either<Failure, AbsenceEntity?>> call({required String params}) =>
      repo.watchAbsence(params);
}

/// The bookings an absence touches, live.
class WatchAbsenceAffectedUsecase extends StreamUsecase<List<AffectedRow>, String> {
  const WatchAbsenceAffectedUsecase({required this.repo});

  final AbsenceRepo repo;

  @override
  Stream<Either<Failure, List<AffectedRow>>> call({required String params}) =>
      repo.watchAffected(params);
}

/// A doctor's absences ahead.
class WatchDoctorAbsencesUsecase extends StreamUsecase<List<AbsenceEntity>, String> {
  const WatchDoctorAbsencesUsecase({required this.repo});

  final AbsenceRepo repo;

  @override
  Stream<Either<Failure, List<AbsenceEntity>>> call({required String params}) =>
      repo.watchOfDoctor(params);
}
