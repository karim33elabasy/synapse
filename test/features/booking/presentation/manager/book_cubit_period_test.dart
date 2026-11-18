import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/booking/presentation/manager/book_cubit.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patients_usecase.dart';

class _Patients extends Mock implements WatchPatientsUsecase {}

class _Services extends Mock implements WatchServicesUsecase {}

class _Doctors extends Mock implements WatchDoctorsUsecase {}

class _Rules extends Mock implements WatchAllServiceRulesUsecase {}

class _Branches extends Mock implements WatchBranchesUsecase {}

class _Clinic extends Mock implements WatchClinicRulesUsecase {}

class _Settings extends Mock implements WatchBookingSettingsUsecase {}

class _Free extends Mock implements WatchFreeTimesUsecase {}

class _Days extends Mock implements WatchDayChoicesUsecase {}

class _Advise extends Mock implements AdviseVisitKindUsecase {}

class _Book extends Mock implements BookAppointmentUsecase {}

class _Clock extends Mock implements ClockService {}

BookState _with(BookingPolicy p) =>
    const BookState().copyWith(settings: BookingSettings(policy: p));

void main() {
  group('BookState shows what the policy allows', () {
    test('fixed_time: times only', () {
      final BookState s = _with(BookingPolicy.fixedTime);
      expect(s.showsTimes, isTrue);
      expect(s.showsPeriods, isFalse);
      expect(s.walkInOnly, isFalse);
    });

    test('period and booking_order: periods only', () {
      for (final BookingPolicy p in <BookingPolicy>[
        BookingPolicy.period,
        BookingPolicy.bookingOrder,
      ]) {
        final BookState s = _with(p);
        expect(s.showsTimes, isFalse, reason: p.name);
        expect(s.showsPeriods, isTrue, reason: p.name);
      }
    });

    // Mixed is fixed time plus walk-ins (spec 010 FR-011): times only, no period list.
    test('mixed: times, walk-ins are seen between them', () {
      final BookState s = _with(BookingPolicy.mixed);
      expect(s.showsTimes, isTrue);
      expect(s.showsPeriods, isFalse);
    });

    test('walk_in: nothing to pick, the sheet points to the Walk-in action', () {
      final BookState s = _with(BookingPolicy.walkIn);
      expect(s.showsTimes, isFalse);
      expect(s.showsPeriods, isFalse);
      expect(s.walkInOnly, isTrue);
    });
  });

  group('savePeriod', () {
    BookCubit cubit() => BookCubit(
      watchPatientsUsecase: _Patients(),
      watchServicesUsecase: _Services(),
      watchDoctorsUsecase: _Doctors(),
      watchAllServiceRulesUsecase: _Rules(),
      watchBranchesUsecase: _Branches(),
      watchClinicRulesUsecase: _Clinic(),
      watchBookingSettingsUsecase: _Settings(),
      watchFreeTimesUsecase: _Free(),
      watchDayChoicesUsecase: _Days(),
      adviseVisitKindUsecase: _Advise(),
      bookAppointmentUsecase: _Book(),
      clock: _Clock(),
      member: null,
    );

    test('asks for the patient first', () async {
      final BookCubit c = cubit();
      await c.savePeriod();
      expect(c.state.missing, BookMissing.patient);
      expect(c.state.savedId, isNull);
      await c.close();
    });
  });
}
