import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/phone_util.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/repo/patients_repo.dart';

class FindByPhoneParams {
  const FindByPhoneParams({required this.phoneInput, this.exceptPatientId});

  /// As typed.
  final String phoneInput;
  final String? exceptPatientId;
}

/// People already registered on a phone number. Invalid input gives an empty list.
class FindPatientsByPhoneUsecase
    extends MainUsecase<List<PatientSummaryEntity>, FindByPhoneParams> {
  const FindPatientsByPhoneUsecase({required this.repo});

  final PatientsRepo repo;

  @override
  Future<Either<Failure, List<PatientSummaryEntity>>> call({
    required FindByPhoneParams params,
  }) async {
    final PhoneNumber? phone = PhoneUtil.parse(params.phoneInput);
    if (phone == null) {
      return const Right<Failure, List<PatientSummaryEntity>>(
        <PatientSummaryEntity>[],
      );
    }
    return repo.findByPhone(
      phone: phone,
      exceptPatientId: params.exceptPatientId,
    );
  }
}
