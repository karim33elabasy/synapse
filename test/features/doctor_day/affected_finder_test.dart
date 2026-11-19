import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/domain/rules/affected_finder.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';

/// Runs the shared case file specs/011-doctor-absence/contracts/affected-cases.json.
void main() {
  final Map<String, dynamic> file =
      jsonDecode(File('specs/011-doctor-absence/contracts/affected-cases.json').readAsStringSync())
          as Map<String, dynamic>;
  // "clinicToday = 2026-11-24" in the file's "about".
  final String today = RegExp(
    r'clinicToday = (\d{4}-\d{2}-\d{2})',
  ).firstMatch(file['about'] as String)!.group(1)!;

  for (final dynamic raw in file['cases'] as List<dynamic>) {
    final Map<String, dynamic> c = raw as Map<String, dynamic>;
    test(c['name'] as String, () {
      final Map<String, dynamic> a = c['absence'] as Map<String, dynamic>;
      final AbsenceEntity absence = AbsenceEntity(
        id: 'abs',
        doctorId: a['doctor'] as String,
        branchIds: (a['branches'] as List<dynamic>?)?.cast<String>(),
        fromDate: a['from'] as String,
        toDate: a['to'] as String,
        fromMin: a['fromMin'] as int?,
        toMin: a['toMin'] as int?,
        reason: DayAbsenceReason.sick,
      );
      final List<AffectedRow> candidates = <AffectedRow>[
        for (final dynamic x in c['appointments'] as List<dynamic>? ?? const <dynamic>[])
          _booking(x as Map<String, dynamic>),
        for (final dynamic x in c['walkIns'] as List<dynamic>? ?? const <dynamic>[])
          _walkIn(x as Map<String, dynamic>, today),
      ];
      final Map<String, (int, int)> periods = <String, (int, int)>{
        for (final dynamic p in c['periods'] as List<dynamic>? ?? const <dynamic>[])
          (p as Map<String, dynamic>)['id'] as String: (p['starts'] as int, p['ends'] as int),
      };
      final List<AffectedRow> found = AffectedFinder.find(
        absence: absence,
        candidates: candidates,
        today: today,
        periods: periods,
        doctorBranches: (a['doctorBranches'] as List<dynamic>?)?.cast<String>() ?? const <String>[],
      );
      expect(
        found.map((AffectedRow r) => r.appointmentId).toList(),
        (c['expect'] as List<dynamic>).cast<String>(),
      );
    });
  }

  test('a booking given twice is listed once', () {
    final AbsenceEntity absence = AbsenceEntity.fake();
    final AffectedRow r = AffectedRow.fake();
    expect(
      AffectedFinder.find(absence: absence, candidates: <AffectedRow>[r, r], today: '2026-11-24'),
      <AffectedRow>[r],
    );
  });
}

AffectedRow _booking(Map<String, dynamic> x) => AffectedRow(
  appointmentId: x['id'] as String,
  doctorId: x['doctor'] as String,
  coveredForDoctorId: x['coveredFor'] as String?,
  branchId: x['branch'] as String,
  date: x['date'] as String,
  status: x['status'] as String,
  contactId: 'c-${x['id']}',
  startsMin: x['starts'] as int?,
  periodId: x['period'] as String?,
  bookingNo: x['bookingNo'] as int?,
  ticketStatus: x['ticket'] as String?,
);

AffectedRow _walkIn(Map<String, dynamic> x, String today) => AffectedRow(
  appointmentId: x['id'] as String,
  doctorId: x['doctor'] as String,
  branchId: x['branch'] as String,
  date: today,
  status: 'arrived',
  contactId: 'c-${x['id']}',
  isWalkIn: true,
  ticketStatus: x['ticket'] as String?,
);
