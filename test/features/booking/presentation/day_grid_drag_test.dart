import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/entities/doctor_hours.dart';
import 'package:synapse/features/booking/presentation/widgets/day_grid.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/schedule_entity.dart';

import '../../../helpers/pump_app.dart';

void main() {
  testWidgets('dragging a booking one hour down moves it to that time', (
    WidgetTester tester,
  ) async {
    (String, int)? dropped;
    const AppointmentEntity a = AppointmentEntity(
      id: 'a1',
      branchId: 'b',
      doctorId: 'd1',
      contactId: 'c',
      kind: AppointmentKind.newVisit,
      source: AppointmentSource.desk,
      date: '2026-11-16',
      status: AppointmentStatus.booked,
      startsMin: 10 * 60,
      endsMin: 10 * 60 + 30,
      patientName: 'Ahmed',
    );
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext _, GoRouterState _) => Material(
            child: DayGrid(
              day: DateTime(2026, 11, 16),
              doctors: const <DoctorEntity>[
                DoctorEntity(
                  id: 'd1',
                  name: 'Hala',
                  departmentId: 'x',
                  offersAllOfSpecialty: true,
                  isActive: true,
                ),
              ],
              appointments: const <AppointmentEntity>[a],
              hours: const <String, DoctorHours>{
                'd1': DoctorHours(schedules: <ScheduleEntity>[], periods: []),
              },
              clashIds: const <String>{},
              isLate: (_) => false,
              onOpen: (_) {},
              canMove: true,
              onDrop: (AppointmentEntity x, String doctorId, int startsMin) async =>
                  dropped = (doctorId, startsMin),
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router, settle: false);
    await tester.pump(const Duration(milliseconds: 100));
    // Four slots of 15 minutes = one hour.
    await tester.drag(
      find.byKey(const ValueKey<String>('drag_a1')),
      const Offset(0, DayGrid.slotHeight * 4),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(dropped, ('d1', 11 * 60));
  });
}
