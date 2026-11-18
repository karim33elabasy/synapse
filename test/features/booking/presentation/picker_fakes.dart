import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/region/visit_settings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/booking/domain/rules/free_times.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_service_rule_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patients_usecase.dart';
import 'package:synapse/features/queue/domain/usecases/queue_usecases.dart';

/// A small clinic for the doctor-picker tests: two dentists and one skin doctor at one branch.
/// The clock is Monday 16 Nov 2026, 18:00 in Cairo.
final DateTime pickerNow = DateTime.utc(2026, 11, 16, 16);
final DateTime pickerToday = DateTime(2026, 11, 16);
final DateTime pickerTomorrow = DateTime(2026, 11, 17);

const DoctorEntity hala = DoctorEntity(
  id: 'd1',
  name: 'Hala Samir',
  departmentId: 'den',
  offersAllOfSpecialty: true,
  isActive: true,
  departmentName: 'Dental',
);
const DoctorEntity omar = DoctorEntity(
  id: 'd2',
  name: 'Omar Fathy',
  departmentId: 'den',
  offersAllOfSpecialty: true,
  isActive: true,
  departmentName: 'Dental',
);
const DoctorEntity sara = DoctorEntity(
  id: 'd3',
  name: 'Sara Adel',
  departmentId: 'skin',
  offersAllOfSpecialty: true,
  isActive: true,
  departmentName: 'Skin',
);

const List<DepartmentEntity> pickerDepartments = <DepartmentEntity>[
  DepartmentEntity(
    id: 'den',
    name: 'Dental',
    nameI18n: <String, String>{},
    colorIndex: 0,
    isActive: true,
  ),
  DepartmentEntity(
    id: 'skin',
    name: 'Skin',
    nameI18n: <String, String>{},
    colorIndex: 1,
    isActive: true,
  ),
];

final PatientSummaryEntity pickerPatient = PatientSummaryEntity(
  id: 'c1',
  code: 'MN-A-000001',
  fullName: 'Ahmed Mostafa',
  phone: '+201001234567',
  updatedAt: DateTime.utc(2026, 11),
);

/// Hala: on shift today, free from 19:00. Omar: on shift today, free from 18:30 (the soonest).
/// Sara: off today, back tomorrow at 10:00.
Map<String, List<DayChoice>> pickerDays() => <String, List<DayChoice>>{
  'd1': <DayChoice>[
    DayChoice(day: pickerToday, works: true, free: 3, firstFreeMin: 19 * 60),
    DayChoice(day: pickerTomorrow, works: true, free: 8, firstFreeMin: 17 * 60),
  ],
  'd2': <DayChoice>[
    DayChoice(day: pickerToday, works: true, free: 5, firstFreeMin: 18 * 60 + 30),
    DayChoice(day: pickerTomorrow, works: false, free: 0),
  ],
  'd3': <DayChoice>[
    DayChoice(day: pickerToday, works: false, free: 0),
    DayChoice(day: pickerTomorrow, works: true, free: 6, firstFreeMin: 10 * 60),
  ],
};

Stream<Either<Failure, T>> one<T>(T v) => Stream<Either<Failure, T>>.value(Right<Failure, T>(v));

class FakeWatchDoctors extends Fake implements WatchDoctorsUsecase {
  FakeWatchDoctors([this.doctors = const <DoctorEntity>[hala, omar, sara]]);

  final List<DoctorEntity> doctors;

  @override
  Stream<Either<Failure, List<DoctorEntity>>> call({required WatchDoctorsParams params}) =>
      one(doctors);
}

class FakeWatchDepartments extends Fake implements WatchDepartmentsUsecase {
  FakeWatchDepartments([this.departments = pickerDepartments]);

  final List<DepartmentEntity> departments;

  @override
  Stream<Either<Failure, List<DepartmentEntity>>> call({required NoParams params}) =>
      one(departments);
}

class FakeWatchDayChoices extends Fake implements WatchDayChoicesUsecase {
  FakeWatchDayChoices([Map<String, List<DayChoice>>? days]) : days = days ?? pickerDays();

  final Map<String, List<DayChoice>> days;

  @override
  Stream<Either<Failure, List<DayChoice>>> call({required DayChoicesParams params}) =>
      one(days[params.doctorId] ?? const <DayChoice>[]);
}

class FakeWatchWaiting extends Fake implements WatchWaitingCountsUsecase {
  FakeWatchWaiting([this.waiting = const <String, int>{}]);

  final Map<String, int> waiting;

  @override
  Stream<Either<Failure, Map<String, int>>> call({required BranchDay params}) => one(waiting);
}

class FakeWatchClinicRules extends Fake implements WatchClinicRulesUsecase {
  FakeWatchClinicRules([this.bookBy = BookBy.both]);

  final BookBy bookBy;

  @override
  Stream<Either<Failure, ClinicRules>> call({required NoParams params}) =>
      one(ClinicRules(visit: VisitSettings(bookBy: bookBy)));
}

class FakeWatchSettings extends Fake implements WatchBookingSettingsUsecase {
  @override
  Stream<Either<Failure, BookingSettings>> call({required String params}) =>
      one(const BookingSettings());
}

class FakeWatchPatients extends Fake implements WatchPatientsUsecase {
  @override
  Stream<Either<Failure, List<PatientSummaryEntity>>> call({required WatchPatientsParams params}) =>
      one(<PatientSummaryEntity>[pickerPatient]);
}

class FakeWatchServices extends Fake implements WatchServicesUsecase {
  @override
  Stream<Either<Failure, List<ServiceEntity>>> call({required WatchServicesParams params}) =>
      one(const <ServiceEntity>[]);
}

class FakeWatchRules extends Fake implements WatchAllServiceRulesUsecase {
  @override
  Stream<Either<Failure, List<DoctorServiceRuleEntity>>> call({required NoParams params}) =>
      one(const <DoctorServiceRuleEntity>[]);
}

class FakeWatchBranches extends Fake implements WatchBranchesUsecase {
  @override
  Stream<Either<Failure, List<DoctorBranchEntity>>> call({required NoParams params}) =>
      one(const <DoctorBranchEntity>[DoctorBranchEntity(id: 'b1', name: 'Main')]);
}

/// Every doctor has the same free times on any day: 18:30, 19:00 and 19:30.
class FakeWatchFreeTimes extends Fake implements WatchFreeTimesUsecase {
  @override
  Stream<Either<Failure, List<FreeTime>>> call({required FreeTimesParams params}) =>
      one(const <FreeTime>[
        FreeTime(startsMin: 18 * 60 + 30, endsMin: 19 * 60, part: PartOfDay.evening),
        FreeTime(startsMin: 19 * 60, endsMin: 19 * 60 + 30, part: PartOfDay.evening),
        FreeTime(startsMin: 19 * 60 + 30, endsMin: 20 * 60, part: PartOfDay.evening),
      ]);
}

class FakeAdvise extends Fake implements AdviseVisitKindUsecase {
  @override
  Future<Either<Failure, VisitAdvice>> call({
    required ({String contactId, String doctorId, DateTime day}) params,
  }) async => const Right<Failure, VisitAdvice>(
    VisitAdvice(kind: AppointmentKind.newVisit, reason: AdviceReason.firstVisit),
  );
}

/// Keeps what was booked.
class FakeBook extends Fake implements BookAppointmentUsecase {
  BookParams? booked;

  @override
  Future<Either<Failure, String>> call({required BookParams params}) async {
    booked = params;
    return const Right<Failure, String>('new-booking');
  }
}

/// The chosen doctor's bookings of the day: one booked patient at 18:00.
class FakeWatchDoctorDay extends Fake implements WatchDoctorDayUsecase {
  @override
  Stream<Either<Failure, List<AppointmentEntity>>> call({
    required ({String doctorId, DateTime day}) params,
  }) => one(<AppointmentEntity>[
    AppointmentEntity(
      id: 'a-${params.doctorId}',
      branchId: 'b1',
      doctorId: params.doctorId,
      contactId: 'c9',
      kind: AppointmentKind.newVisit,
      source: AppointmentSource.desk,
      date: '2026-11-16',
      status: AppointmentStatus.booked,
      startsMin: 18 * 60,
      endsMin: 18 * 60 + 30,
      patientName: 'Mona Nabil',
    ),
  ]);
}
