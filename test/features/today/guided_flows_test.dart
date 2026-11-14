import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/today/domain/entities/today_entities.dart';
import 'package:synapse/features/today/domain/rules/guided_flows.dart';

void main() {
  TodayTicket ticket({required int owed}) => TodayTicket(
    id: 't1',
    appointmentId: 'a1',
    contactId: 'c1',
    patientName: 'Ahmed',
    doctorId: 'd1',
    doctorName: 'Hala',
    ticketNo: 'A-5',
    status: 'waiting',
    arrivedAt: DateTime.utc(2026, 11, 14, 9),
    doneAt: null,
    hasVisit: false,
    owedMinor: owed,
    nextBooked: false,
  );

  test('the arrival flow: the collect step is done once the invoice is paid', () {
    final DateTime now = DateTime.utc(2026, 11, 14, 9, 30);
    List<GuidedFlow> flows(int owed) => GuidedFlows.of(
      data: TodayData(tickets: <TodayTicket>[ticket(owed: owed)]),
      ticked: const <String>{},
      dayOpen: true,
      now: now,
      money: (int m) => '$m',
    );
    GuidedStep fee(int owed) =>
        flows(owed).single.steps.firstWhere((GuidedStep s) => s.id.endsWith(':fee'));
    expect(fee(30000).done, isFalse);
    expect(fee(0).done, isTrue);
    expect(flows(30000).single.next!.id.endsWith(':phone'), isTrue);
    // No open day: the start-of-day flow comes first.
    final List<GuidedFlow> noDay = GuidedFlows.of(
      data: const TodayData(),
      ticked: const <String>{},
      dayOpen: false,
      now: now,
      money: (int m) => '$m',
    );
    expect(noDay.single.kind, GuidedFlowKind.start);
  });
}
