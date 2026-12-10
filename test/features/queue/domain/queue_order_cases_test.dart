import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/queue/domain/rules/queue_rules.dart';

int _min(String hhmm) {
  final List<String> p = hhmm.split(':');
  return int.parse(p[0]) * 60 + int.parse(p[1]);
}

void main() {
  final Map<String, dynamic> file =
      jsonDecode(
            File(
              'specs/010-booking-policies-conflicts/contracts/queue-order-cases.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  for (final Map<String, dynamic> c
      in (file['cases'] as List<dynamic>).cast<Map<String, dynamic>>()) {
    test(c['name'] as String, () {
      final QueueContext ctx = QueueContext(
        policy: BookingPolicy.fromWire(c['mode']),
        inRoomNo: c['in_room_no'] as int?,
        doneNos: ((c['done_nos'] as List<dynamic>?) ?? <dynamic>[]).cast<int>(),
        queueRule: c['queue_rule'] == null
            ? QueueRule.firstDue
            : QueueRule.fromValue(c['queue_rule'] as String),
        nowMin: c['now'] == null ? 0 : _min(c['now'] as String),
      );
      final List<QueueInput> tickets = <QueueInput>[
        for (final Map<String, dynamic> t
            in (c['tickets'] as List<dynamic>).cast<Map<String, dynamic>>())
          QueueInput(
            id: t['id'] as String,
            arrivedMin: _min(t['arrived'] as String),
            bookingNo: t['no'] as int?,
            startsMin: t['starts'] == null ? null : _min(t['starts'] as String),
            urgent: t['urgent'] == true,
            walkIn: t['walk_in'] == true,
          ),
      ];
      expect(orderQueue(tickets, ctx).map((QueueInput t) => t.id).toList(), c['expect']);
      expect(
        tickets.where((QueueInput t) => isArrivedLate(t, ctx)).map((QueueInput t) => t.id).toSet(),
        ((c['late'] as List<dynamic>?) ?? <dynamic>[]).cast<String>().toSet(),
      );
    });
  }
}
