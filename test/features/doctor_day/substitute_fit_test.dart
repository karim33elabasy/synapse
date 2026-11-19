import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';
import 'package:synapse/features/doctor_day/domain/rules/substitute_fit.dart';

/// Runs the shared case file specs/011-doctor-absence/contracts/substitute-cases.json.
void main() {
  final Map<String, dynamic> file =
      jsonDecode(
            File('specs/011-doctor-absence/contracts/substitute-cases.json').readAsStringSync(),
          )
          as Map<String, dynamic>;
  final Map<String, dynamic> b = file['booking'] as Map<String, dynamic>;
  final SubstituteBooking booking = SubstituteBooking(
    doctorId: b['doctor'] as String,
    branchId: b['branch'] as String,
    departmentId: b['department'] as String?,
    serviceId: b['service'] as String?,
  );
  final List<SubstituteCandidate> doctors = <SubstituteCandidate>[
    for (final dynamic raw in file['doctors'] as List<dynamic>)
      SubstituteCandidate(
        id: (raw as Map<String, dynamic>)['id'] as String,
        name: raw['id'] as String,
        departmentId: raw['department'] as String?,
        branchIds: (raw['branches'] as List<dynamic>?)?.cast<String>(),
        serviceIds: <String>{...(raw['services'] as List<dynamic>).cast<String>()},
        onShift: (raw['onShift'] as bool?) ?? false,
        absent: (raw['absent'] as bool?) ?? false,
        load: (raw['load'] as int?) ?? 0,
      ),
  ];
  final SubstituteRanking ranking = SubstituteFit.rank(
    booking: booking,
    doctors: doctors,
    defaultSubstituteId: file['defaultSubstitute'] as String?,
  );

  test('the qualifying doctors come in the expected order and groups', () {
    final List<dynamic> expected = file['expect'] as List<dynamic>;
    expect(ranking.options.map((SubstituteOption o) => o.doctorId).toList(), <String>[
      for (final dynamic e in expected) (e as Map<String, dynamic>)['doctor'] as String,
    ]);
    for (int i = 0; i < expected.length; i++) {
      final Map<String, dynamic> e = expected[i] as Map<String, dynamic>;
      final SubstituteOption o = ranking.options[i];
      expect(o.group.name, e['group'], reason: o.doctorId);
      expect(o.suggested, (e['suggested'] as bool?) ?? false, reason: o.doctorId);
    }
  });

  test('the others are left out, each with its reason', () {
    final Map<String, dynamic> excluded = file['excluded'] as Map<String, dynamic>;
    final Map<String, SubstituteExclusion> want = <String, SubstituteExclusion>{
      for (final MapEntry<String, dynamic> e in excluded.entries)
        e.key: switch (e.value as String) {
          'does not offer the service' => SubstituteExclusion.noService,
          'other branch' => SubstituteExclusion.otherBranch,
          _ => SubstituteExclusion.absent,
        },
    };
    for (final MapEntry<String, SubstituteExclusion> e in want.entries) {
      expect(ranking.excluded[e.key], e.value, reason: e.key);
    }
    expect(ranking.best?.doctorId, 'mona');
  });

  test('a booking with no service takes the same department', () {
    final SubstituteRanking r = SubstituteFit.rank(
      booking: const SubstituteBooking(doctorId: 'hany', branchId: 'b1', departmentId: 'derm'),
      doctors: doctors,
    );
    expect(r.options.map((SubstituteOption o) => o.doctorId), <String>['sara', 'mona', 'ali']);
    expect(r.excluded['omar'], SubstituteExclusion.noService);
    expect(r.best?.doctorId, 'sara');
  });
}
