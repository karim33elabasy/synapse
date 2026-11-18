import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/region/visit_settings.dart';
import 'package:synapse/features/booking/domain/rules/doctor_choice.dart';
import 'package:synapse/features/booking/presentation/book_sheet.dart';
import 'package:synapse/features/booking/presentation/manager/book_cubit.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';

import '../../../helpers/fake_clock.dart';
import '../../../helpers/pump_app.dart';
import 'picker_fakes.dart';

BookCubit _cubit(
  FakeBook book, {
  BookBy bookBy = BookBy.both,
  List<DoctorEntity> doctors = const <DoctorEntity>[hala, omar, sara],
  Map<String, List<DayChoice>>? days,
}) => BookCubit(
  watchPatientsUsecase: FakeWatchPatients(),
  watchServicesUsecase: FakeWatchServices(),
  watchDoctorsUsecase: FakeWatchDoctors(doctors),
  watchAllServiceRulesUsecase: FakeWatchRules(),
  watchBranchesUsecase: FakeWatchBranches(),
  watchClinicRulesUsecase: FakeWatchClinicRules(bookBy),
  watchBookingSettingsUsecase: FakeWatchSettings(),
  watchFreeTimesUsecase: FakeWatchFreeTimes(),
  watchDayChoicesUsecase: FakeWatchDayChoices(days),
  adviseVisitKindUsecase: FakeAdvise(),
  watchDepartmentsUsecase: FakeWatchDepartments(),
  bookAppointmentUsecase: book,
  watchDoctorDayUsecase: FakeWatchDoctorDay(),
  watchWaitingCountsUsecase: FakeWatchWaiting(const <String, int>{'d1': 2}),
  clock: FakeClockService(pickerNow),
  member: null,
);

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  group('BookCubit: who will see the patient', () {
    test('a specialty picks its first available doctor; one time, then save', () async {
      final FakeBook book = FakeBook();
      final BookCubit c = _cubit(book)..start(patient: pickerPatient);
      await _settle();
      // Two specialties and none chosen: the app picks nobody.
      expect(c.state.doctor, isNull);
      expect(c.state.picker.rows, hasLength(3));

      c.chooseDepartment('den');
      await _settle();
      expect(c.state.doctor?.id, 'd2', reason: 'Omar is free at 18:30, before Hala (19:00)');
      expect(c.state.doctorByApp, isTrue);
      expect(c.state.day, pickerToday);

      c.chooseTime(c.state.freeTimes.first);
      await c.save();
      expect(c.state.savedId, 'new-booking');
      expect(book.booked?.doctorId, 'd2');
      expect(book.booked?.contactId, 'c1');
      expect(book.booked?.date, pickerToday);
      expect(book.booked?.startsMin, 18 * 60 + 30);
      await c.close();
    });

    test('the patient asked for another doctor: one tap, and the app stops choosing', () async {
      final BookCubit c = _cubit(FakeBook())..start(patient: pickerPatient);
      await _settle();
      c.chooseDepartment('den');
      await _settle();
      c.chooseDoctor(hala);
      await _settle();
      expect(c.state.doctor?.id, 'd1');
      expect(c.state.doctorByApp, isFalse);
      // The specialty of the asked doctor stays; the choice is not taken back.
      c.chooseDepartment('den');
      await _settle();
      expect(c.state.doctor?.id, 'd1');
      await c.close();
    });

    test('the first available doctor is off today: the day moves to the first free day', () async {
      final BookCubit c = _cubit(FakeBook())..start(patient: pickerPatient);
      await _settle();
      c.chooseDepartment('skin');
      await _settle();
      expect(c.state.doctor?.id, 'd3');
      expect(c.state.day, pickerTomorrow);
      await c.close();
    });

    test('a day chosen by the caller is kept', () async {
      final BookCubit c = _cubit(FakeBook())..start(patient: pickerPatient, day: pickerToday);
      await _settle();
      c.chooseDepartment('skin');
      await _settle();
      expect(c.state.doctor?.id, 'd3');
      expect(c.state.day, pickerToday);
      await c.close();
    });

    test('one specialty in the clinic: the doctor is chosen as the sheet opens', () async {
      final BookCubit c = _cubit(FakeBook(), doctors: const <DoctorEntity>[hala, omar])
        ..start(patient: pickerPatient);
      await _settle();
      expect(c.state.picker.showsSpecialties, isFalse);
      expect(c.state.doctor?.id, 'd2');
      await c.close();
    });

    test("today's doctors: every specialty, working today, and the day is today", () async {
      final BookCubit c = _cubit(FakeBook())..start(patient: pickerPatient);
      await _settle();
      c.chooseDepartment('skin');
      await _settle();
      expect(c.state.day, pickerTomorrow);

      c.chooseTodayOnly(true);
      await _settle();
      expect(c.state.day, pickerToday);
      expect(c.state.doctorsToChoose.map((DoctorEntity d) => d.id), <String>['d2', 'd1']);
      // Sara does not work today, so she is no longer the chosen doctor.
      expect(c.state.doctor, isNull);
      await c.close();
    });

    test('a doctor given by the caller is kept and shows its specialty', () async {
      final BookCubit c = _cubit(FakeBook())..start(patient: pickerPatient, doctorId: 'd1');
      await _settle();
      expect(c.state.doctor?.id, 'd1');
      expect(c.state.doctorByApp, isFalse);
      expect(c.state.departmentId, 'den');
      await c.close();
    });

    test('the clinic books by doctor: nobody is chosen by the app', () async {
      final BookCubit c = _cubit(FakeBook(), bookBy: BookBy.doctor)..start(patient: pickerPatient);
      await _settle();
      expect(c.state.picker.showsSpecialties, isFalse);
      expect(c.state.doctor, isNull);
      expect(c.state.doctorsToChoose, hasLength(3));
      await c.close();
    });

    test('Save says what is missing, in order', () async {
      final BookCubit c = _cubit(FakeBook(), bookBy: BookBy.specialty)..start();
      await _settle();
      await c.save();
      expect(c.state.missing, BookMissing.patient);
      c.choosePatient(pickerPatient);
      await c.save();
      expect(c.state.missing, BookMissing.specialty);
      c.chooseDepartment('den');
      await _settle();
      await c.save();
      expect(c.state.missing, BookMissing.time);
      await c.close();
    });
  });

  testWidgets('Book sheet: tap the specialty, the first free doctor is chosen, tap a time, save', (
    WidgetTester tester,
  ) async {
    final FakeBook book = FakeBook();
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext context, _) => Scaffold(
            body: Center(
              child: TextButton(
                key: const ValueKey<String>('open'),
                onPressed: () =>
                    showBookSheet(context, createCubit: () => _cubit(book), patient: pickerPatient),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router, settle: false);
    await tester.tap(find.byKey(const ValueKey<String>('open')));
    for (int i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }

    // Specialty chips and the shortcut are there; every doctor is listed until one is chosen.
    expect(find.byKey(const ValueKey<String>('book_specialty_den')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('book_today_doctors')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('book_doctor_d3')), findsOneWidget);

    // Save too early: one plain sentence says what is missing.
    await tester.tap(find.byKey(const ValueKey<String>('book_save')));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Choose the doctor.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('book_specialty_den')));
    for (int i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(find.byKey(const ValueKey<String>('book_doctor_d3')), findsNothing);
    expect(find.text('First free'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('book_picked_by_app')), findsOneWidget);
    expect(find.textContaining('First free time: today 6:30'), findsOneWidget);
    // Omar's bookings of the day are in the sheet, read-only.
    expect(find.text('Mona Nabil'), findsOneWidget);

    final Finder time = find.byKey(const ValueKey<String>('book_time_1110'));
    await tester.ensureVisible(time);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(time);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byKey(const ValueKey<String>('book_save')));
    for (int i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }

    expect(book.booked?.doctorId, 'd2');
    expect(book.booked?.startsMin, 18 * 60 + 30);
    expect(find.byKey(const ValueKey<String>('book_save')), findsNothing);
    // The toast leaves by itself.
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(seconds: 1));
  });
}
