import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/doctor_day/domain/rules/late_planner.dart';

/// specs/011 US4: the shared case file `contracts/late-cases.json` through
/// [LatePlanner.shiftChange].
void main() {
  final Map<String, dynamic> file =
      jsonDecode(File('specs/011-doctor-absence/contracts/late-cases.json').readAsStringSync())
          as Map<String, dynamic>;

  ShiftPolicy policyOf(String p) => switch (p) {
    'fixed' => ShiftPolicy.fixedTime,
    'period' => ShiftPolicy.period,
    _ => ShiftPolicy.bookingOrder,
  };

  for (final dynamic raw in file['cases'] as List<dynamic>) {
    final Map<String, dynamic> c = raw as Map<String, dynamic>;
    test(c['name'] as String, () {
      final Map<String, dynamic> shift = c['shift'] as Map<String, dynamic>;
      final Map<String, dynamic> change = c['change'] as Map<String, dynamic>;
      final Map<String, dynamic> expected = c['expect'] as Map<String, dynamic>;
      final ShiftOutcome out = LatePlanner.shiftChange(
        shiftStarts: shift['starts'] as int,
        shiftEnds: shift['ends'] as int,
        startMin: change['startMin'] as int?,
        endsMin: change['endsMin'] as int?,
        capacity: shift['capacity'] as int?,
        bookings: <ShiftBooking>[
          for (final dynamic b in c['bookings'] as List<dynamic>)
            ShiftBooking(
              id: (b as Map<String, dynamic>)['id'] as String,
              policy: policyOf(c['policy'] as String),
              startsMin: b['starts'] as int?,
              bookingNo: b['bookingNo'] as int?,
            ),
        ],
      );
      if (expected.containsKey('moved')) {
        expect(out.moved, (expected['moved'] as Map<String, dynamic>).cast<String, int>());
      }
      expect(out.listed, (expected['listed'] as List<dynamic>).cast<String>());
      if (expected.containsKey('calls')) {
        expect(out.startsLater, (expected['calls'] as Map<String, dynamic>).keys.toList());
      }
    });
  }
}
