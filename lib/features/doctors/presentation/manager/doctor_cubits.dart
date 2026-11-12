import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';
import 'package:synapse/core/sync/domain/usecases/sync_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/price_usecases.dart';
import 'package:synapse/features/doctors/domain/entities/clinic_calendar_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_week_entry_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/entities/schedule_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/day_week_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/offered_services_stream.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';

/// The doctors list, live, filtered by the search text and the "show turned-off" switch.
class DoctorsListCubit extends StreamCubit<List<DoctorEntity>> {
  DoctorsListCubit({required this.watchUsecase});

  final WatchDoctorsUsecase watchUsecase;
  String _query = '';
  bool _includeInactive = false;

  String get query => _query;
  bool get includeInactive => _includeInactive;

  void watch({String? query, bool? includeInactive}) {
    _query = query ?? _query;
    _includeInactive = includeInactive ?? _includeInactive;
    listenTo(
      watchUsecase(
        params: WatchDoctorsParams(query: _query, includeInactive: _includeInactive),
      ),
    );
  }
}

/// The clinic's specialties, live (the specialty picker and the names in the list).
class DepartmentsCubit extends StreamCubit<List<DepartmentEntity>> {
  DepartmentsCubit({required this.watchUsecase});

  final WatchDepartmentsUsecase watchUsecase;

  void watch() => listenTo(watchUsecase(params: const NoParams()));
}

/// Everything the doctor profile shows, read together so the tabs never disagree.
class DoctorProfileData extends Equatable {
  const DoctorProfileData({
    required this.doctor,
    required this.offered,
    required this.candidates,
    required this.currency,
    this.ownPrices = const <String, int>{},
  });

  /// Null when the doctor no longer exists on this PC.
  final DoctorEntity? doctor;
  final List<ServiceEntity> offered;

  /// The active services the doctor does not offer yet (any specialty), for "add a service".
  final List<ServiceEntity> candidates;
  final CurrencyCode currency;

  /// The doctor's own price of each service (item id to minor units), when set.
  final Map<String, int> ownPrices;

  @override
  List<Object?> get props => <Object?>[doctor, offered, candidates, currency, ownPrices];
}

class DoctorProfileCubit extends StreamCubit<DoctorProfileData> {
  DoctorProfileCubit({
    required this.watchDoctorUsecase,
    required this.watchOfferedUsecase,
    required this.watchServicesUsecase,
    required this.watchCurrencyUsecase,
    required this.watchOwnPricesUsecase,
  });

  final WatchDoctorUsecase watchDoctorUsecase;
  final WatchOfferedServicesUsecase watchOfferedUsecase;
  final WatchServicesUsecase watchServicesUsecase;
  final WatchClinicCurrencyUsecase watchCurrencyUsecase;
  final WatchOwnPricesUsecase watchOwnPricesUsecase;

  void watch(String doctorId) {
    final Stream<Either<Failure, DoctorProfileData>> base = combineLatest4(
      watchDoctorUsecase(params: doctorId),
      watchOfferedUsecase(params: doctorId),
      watchServicesUsecase(params: const WatchServicesParams()),
      watchCurrencyUsecase(params: const NoParams()),
      (
        Either<Failure, DoctorEntity?> d,
        Either<Failure, List<ServiceEntity>> o,
        Either<Failure, List<ServiceEntity>> s,
        Either<Failure, CurrencyCode> c,
      ) {
        final Failure? failure =
            d.fold((Failure f) => f, (_) => null) ??
            o.fold((Failure f) => f, (_) => null) ??
            s.fold((Failure f) => f, (_) => null) ??
            c.fold((Failure f) => f, (_) => null);
        if (failure != null) {
          return Left<Failure, DoctorProfileData>(failure);
        }
        final List<ServiceEntity> offered = o.getOrElse(() => const <ServiceEntity>[]);
        final Set<String> offeredIds = <String>{for (final ServiceEntity e in offered) e.id};
        return Right<Failure, DoctorProfileData>(
          DoctorProfileData(
            doctor: d.getOrElse(() => null),
            offered: offered,
            candidates: <ServiceEntity>[
              for (final ServiceEntity e in s.getOrElse(() => const <ServiceEntity>[]))
                if (e.isActive && !offeredIds.contains(e.id)) e,
            ],
            currency: c.getOrElse(() => CurrencyCode.of('EGP')),
          ),
        );
      },
    );
    listenTo(
      combineLatest2<
        Either<Failure, DoctorProfileData>,
        Either<Failure, Map<String, int>>,
        Either<Failure, DoctorProfileData>
      >(
        base,
        watchOwnPricesUsecase(params: doctorId),
        (Either<Failure, DoctorProfileData> p, Either<Failure, Map<String, int>> own) => p.fold(
          (Failure f) => Left<Failure, DoctorProfileData>(f),
          (DoctorProfileData d) => own.fold(
            (Failure f) => Left<Failure, DoctorProfileData>(f),
            (Map<String, int> m) => Right<Failure, DoctorProfileData>(
              DoctorProfileData(
                doctor: d.doctor,
                offered: d.offered,
                candidates: d.candidates,
                currency: d.currency,
                ownPrices: m,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The doctor's schedules, live (the regular week first).
class SchedulesCubit extends StreamCubit<List<ScheduleEntity>> {
  SchedulesCubit({required this.watchUsecase});

  final WatchSchedulesUsecase watchUsecase;

  void watch(String doctorId) => listenTo(watchUsecase(params: doctorId));
}

/// The periods of one schedule, live.
class PeriodsCubit extends StreamCubit<List<PeriodEntity>> {
  PeriodsCubit({required this.watchUsecase});

  final WatchPeriodsUsecase watchUsecase;

  void watch(String scheduleId) => listenTo(watchUsecase(params: scheduleId));
}

/// The clinic's active branches, live.
class BranchesCubit extends StreamCubit<List<DoctorBranchEntity>> {
  BranchesCubit({required this.watchUsecase});

  final WatchBranchesUsecase watchUsecase;

  void watch() => listenTo(watchUsecase(params: const NoParams()));
}

/// The clinic's calendar (time zone and week start), live.
class ClinicCalendarCubit extends StreamCubit<ClinicCalendarEntity> {
  ClinicCalendarCubit({required this.watchUsecase});

  final WatchClinicCalendarUsecase watchUsecase;

  void watch() => listenTo(watchUsecase(params: const NoParams()));
}

/// The Today view for one branch, live and moving with the clinic's clock.
class TodayCubit extends StreamCubit<TodayView> {
  TodayCubit({required this.watchUsecase});

  final WatchTodayUsecase watchUsecase;

  void watch(String branchId) => listenTo(watchUsecase(params: branchId));
}

/// The doctors working in one branch, with their hours, for the week grid.
class WeekCubit extends StreamCubit<List<DoctorWeekEntry>> {
  WeekCubit({required this.watchUsecase});

  final WatchBranchWeekUsecase watchUsecase;

  void watch(String branchId) => listenTo(watchUsecase(params: branchId));
}

/// The sync status, for the "brought up to date" line of the week view.
class SyncStatusCubit extends StreamCubit<SyncStatusEntity> {
  SyncStatusCubit({required this.watchUsecase});

  final WatchSyncStatusUsecase watchUsecase;

  void watch() => listenTo(watchUsecase(params: const NoParams()));
}
