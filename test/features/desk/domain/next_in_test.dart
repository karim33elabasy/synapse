import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/desk/domain/next_in.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

import 'desk_fixtures.dart';

void main() {
  test('normal: in-room goes out, the earliest due goes in, the signal clears', () {
    final s = snap(
      tickets: [
        ticket('t1', status: TicketStatus.inRoom),
        ticket('t2', key: 640),
        ticket('t3', key: 620),
      ],
      signals: [RoomSignalLite(doctorId: 'd1', readyAt: t0)],
    );
    final NextInPlan p = planNextIn(s, 'd1', 't1');
    expect(p.mismatch, isFalse);
    expect(p.outgoing!.id, 't1');
    expect(p.incoming!.id, 't3');
    expect(p.clearRoomSignal, isTrue);
  });

  test('empty queue: nothing goes in', () {
    final NextInPlan p = planNextIn(
      snap(tickets: [ticket('t1', status: TicketStatus.inRoom)]),
      'd1',
      't1',
    );
    expect(p.incoming, isNull);
    expect(p.outgoing!.id, 't1');
  });

  test('empty room: only the head goes in', () {
    final NextInPlan p = planNextIn(snap(tickets: [ticket('t2')]), 'd1', null);
    expect(p.outgoing, isNull);
    expect(p.incoming!.id, 't2');
  });

  test('expected id mismatch is flagged and changes nothing', () {
    final s = snap(
      tickets: [
        ticket('t9', status: TicketStatus.inRoom),
        ticket('t2'),
      ],
    );
    final NextInPlan p = planNextIn(s, 'd1', 't1');
    expect(p.mismatch, isTrue);
    expect(p.incoming, isNull);
    expect(p.outgoing, isNull);
  });
}
