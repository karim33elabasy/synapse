import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/booking/domain/rules/booking_numbers.dart';

void main() {
  final Map<String, dynamic> file =
      jsonDecode(
            File(
              'specs/010-booking-policies-conflicts/contracts/numbering-cases.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  for (final Map<String, dynamic> c
      in (file['cases'] as List<dynamic>).cast<Map<String, dynamic>>()) {
    test(c['name'] as String, () {
      int i = 0;
      final List<ApptLite> appts = <ApptLite>[
        for (final Map<String, dynamic> e
            in (c['existing'] as List<dynamic>).cast<Map<String, dynamic>>())
          ApptLite(
            id: 'a${i++}',
            doctorId: 'd1',
            branchId: 'b1',
            date: '2026-11-20',
            periodId: e['other_period'] == true ? 'p2' : 'p1',
            bookingMode: 'booking_order',
            bookingNo: e['no'] as int?,
            status: e['status'] as String,
            isExtra: e['extra'] == true,
            deletedAt: e['deleted'] == true ? DateTime.utc(2026) : null,
          ),
      ];
      expect(nextBookingNo(appts, periodId: 'p1'), c['expect']);
    });
  }
}
