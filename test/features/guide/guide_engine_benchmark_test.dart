import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/guide/domain/flow_def.dart';
import 'package:synapse/features/guide/domain/guide_engine.dart';
import 'package:synapse/features/guide/domain/guide_facts.dart';
import 'package:synapse/features/guide/domain/today_entities.dart';

/// A busy evening: 200 open items over four doctors must build in under 20 ms on average (SC-007).
void main() {
  test('200 open items build in under 20 ms', () {
    final FlowDefs defs = FlowDefs.parse(File('assets/guide/flows.json').readAsStringSync());
    final DateTime now = DateTime.utc(2026, 11, 20, 19);
    final List<TodayTicket> tickets = <TodayTicket>[
      for (int i = 0; i < 120; i++)
        TodayTicket(
          id: 't$i',
          appointmentId: 'a$i',
          contactId: 'c$i',
          patientName: 'Patient $i',
          doctorId: 'd${i % 4}',
          doctorName: 'Dr ${i % 4}',
          ticketNo: 'A-$i',
          status: i % 3 == 0 ? 'done' : 'waiting',
          arrivedAt: now.subtract(Duration(minutes: i)),
          doneAt: i % 3 == 0 ? now : null,
          hasVisit: i.isEven,
          owedMinor: 20000,
          nextBooked: false,
        ),
    ];
    final List<DoNowItem> attention = <DoNowItem>[
      for (int i = 0; i < 80; i++)
        DoNowItem(
          kind: DoNowKind.values[i % DoNowKind.values.length],
          subjectId: 's$i',
          action: DoNowAction.collect,
          since: now.subtract(Duration(minutes: i)),
          doctorId: 'd${i % 4}',
          label: 'P$i',
          count: 2,
        ),
    ];
    final GuideFacts facts = GuideFacts(
      now: now,
      money: (int m) => '$m',
      today: TodayData(tickets: tickets, nowMinutes: 19 * 60, lastWorkingEndMinutes: 22 * 60),
      attention: attention,
      cash: const GuideCashFacts(known: true, open: true, dayId: 'd', openedBy: 'm'),
      access: const GuideAccess(memberId: 'm', all: true),
    );
    GuideEngine.build(defs, facts); // warm up
    final Stopwatch w = Stopwatch()..start();
    for (int i = 0; i < 50; i++) {
      GuideEngine.build(defs, facts);
    }
    w.stop();
    final double avgMs = w.elapsedMicroseconds / 50 / 1000;
    expect(avgMs, lessThan(20), reason: 'average ${avgMs.toStringAsFixed(2)} ms');
  });
}
