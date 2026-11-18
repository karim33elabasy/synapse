import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/usecases/combine_latest.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/phone_util.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/params/price_params.dart';
import 'package:synapse/features/catalog/domain/repo/catalog_repo.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_service_rule_entity.dart';
import 'package:synapse/features/doctors/domain/params/doctor_params.dart';
import 'package:synapse/features/doctors/domain/repo/doctors_repo.dart';
import 'package:synapse/features/doctors/domain/rules/offered_services.dart';

class WatchDoctorsParams {
  const WatchDoctorsParams({this.query = '', this.includeInactive = false});

  final String query;
  final bool includeInactive;
}

class WatchDoctorsUsecase extends StreamUsecase<List<DoctorEntity>, WatchDoctorsParams> {
  const WatchDoctorsUsecase({required this.repo});

  final DoctorsRepo repo;

  @override
  Stream<Either<Failure, List<DoctorEntity>>> call({required WatchDoctorsParams params}) =>
      repo.watchDoctors(
        query: SearchNormalizer.normalize(params.query),
        includeInactive: params.includeInactive,
      );
}

class WatchDoctorUsecase extends StreamUsecase<DoctorEntity?, String> {
  const WatchDoctorUsecase({required this.repo});

  final DoctorsRepo repo;

  @override
  Stream<Either<Failure, DoctorEntity?>> call({required String params}) => repo.watchDoctor(params);
}

/// The services a doctor offers, live: from the doctor, the clinic's services and the exceptions.
class WatchOfferedServicesUsecase extends StreamUsecase<List<ServiceEntity>, String> {
  const WatchOfferedServicesUsecase({required this.doctorsRepo, required this.catalogRepo});

  final DoctorsRepo doctorsRepo;
  final CatalogRepo catalogRepo;

  @override
  Stream<Either<Failure, List<ServiceEntity>>> call({required String params}) {
    return combineLatest3(
      doctorsRepo.watchDoctor(params),
      catalogRepo.watchServices(includeInactive: true),
      doctorsRepo.watchServiceRules(params),
      (
        Either<Failure, DoctorEntity?> d,
        Either<Failure, List<ServiceEntity>> s,
        Either<Failure, List<DoctorServiceRuleEntity>> r,
      ) {
        final Failure? failure =
            d.fold((Failure f) => f, (_) => null) ??
            s.fold((Failure f) => f, (_) => null) ??
            r.fold((Failure f) => f, (_) => null);
        if (failure != null) {
          return Left<Failure, List<ServiceEntity>>(failure);
        }
        final DoctorEntity? doctor = d.getOrElse(() => null);
        if (doctor == null) {
          return const Right<Failure, List<ServiceEntity>>(<ServiceEntity>[]);
        }
        return Right<Failure, List<ServiceEntity>>(
          OfferedServices.resolve(
            doctor: doctor,
            allServices: s.getOrElse(() => <ServiceEntity>[]),
            rules: r.getOrElse(() => <DoctorServiceRuleEntity>[]),
          ),
        );
      },
    );
  }
}

/// Doctor rules: name 2 to 80 characters, title up to 20, notes up to 1000, phone a valid number when
/// given. Refused without doctors.manage. A name already used by another doctor asks first.
class SaveDoctorUsecase extends MainUsecase<String, SaveDoctorParams> {
  const SaveDoctorUsecase({required this.repo});

  final DoctorsRepo repo;

  static Failure? validate(SaveDoctorParams p) {
    final int n = p.name.trim().length;
    if (n < 2 || n > 80) {
      return const ValidationFailure(
        field: 'name',
        messageKey: DoctorsStrings.validationNameLength,
      );
    }
    if ((p.title ?? '').trim().length > 20) {
      return const ValidationFailure(
        field: 'title',
        messageKey: DoctorsStrings.validationTitleLength,
      );
    }
    if ((p.notes ?? '').length > 1000) {
      return const ValidationFailure(
        field: 'notes',
        messageKey: DoctorsStrings.validationNotesLength,
      );
    }
    final String phone = (p.phoneInput ?? '').trim();
    if (phone.isNotEmpty && PhoneUtil.parse(phone) == null) {
      return const ValidationFailure(field: 'phone', messageKey: DoctorsStrings.validationPhone);
    }
    return null;
  }

  @override
  Future<Either<Failure, String>> call({required SaveDoctorParams params}) async {
    if (params.member == null || !params.member!.can(Permission.doctorsManage)) {
      return const Left<Failure, String>(NotAllowedFailure());
    }
    final Failure? invalid = validate(params);
    if (invalid != null) {
      return Left<Failure, String>(invalid);
    }
    return repo.saveDoctor(params: params);
  }
}

class SetDoctorActiveUsecase extends MainUsecase<Unit, SetDoctorActiveParams> {
  const SetDoctorActiveUsecase({required this.repo});

  final DoctorsRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetDoctorActiveParams params}) async {
    if (params.member == null || !params.member!.can(Permission.doctorsManage)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.setDoctorActive(params: params);
  }
}

/// Needs `doctors.manage`; the server checks it again and the shape of the rule.
class SetDoctorFollowUpUsecase extends MainUsecase<Unit, SetDoctorFollowUpParams> {
  const SetDoctorFollowUpUsecase({required this.repo});

  final DoctorsRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetDoctorFollowUpParams params}) async {
    if (params.member == null || !params.member!.can(Permission.doctorsManage)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.setDoctorFollowUp(params: params);
  }
}

class SetServiceRuleUsecase extends MainUsecase<Unit, SetServiceRuleParams> {
  const SetServiceRuleUsecase({required this.repo});

  final DoctorsRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetServiceRuleParams params}) async {
    if (params.member == null || !params.member!.can(Permission.doctorsManage)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.setServiceRule(params: params);
  }
}

/// A doctor's own price of a service (specs/003 T089): needs catalog.manage, not doctors.manage.
class SetDoctorPriceUsecase extends MainUsecase<Unit, SetDoctorPriceParams> {
  const SetDoctorPriceUsecase({required this.repo});

  final CatalogRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetDoctorPriceParams params}) async {
    if (params.member == null || !params.member!.can(Permission.catalogManage)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    if ((params.newMinor ?? 0) < 0) {
      return const Left<Failure, Unit>(
        ValidationFailure(field: 'price', messageKey: CatalogStrings.priceNegative),
      );
    }
    return repo.setDoctorPrice(params: params);
  }
}

/// The doctor's own prices, live (the services tab shows them beside each service).
class WatchOwnPricesUsecase extends StreamUsecase<Map<String, int>, String> {
  const WatchOwnPricesUsecase({required this.repo});

  final DoctorsRepo repo;

  @override
  Stream<Either<Failure, Map<String, int>>> call({required String params}) =>
      repo.watchOwnPrices(params);
}
