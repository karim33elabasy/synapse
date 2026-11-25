import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/widgets/app_gradient_badge.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/presentation/widgets/ticket_status.dart';

import '../../../helpers/pump_app.dart';

TicketEntity _ticket(TicketStatus s) => TicketEntity(
  id: 't',
  appointmentId: 'a',
  branchId: 'b',
  doctorId: 'd',
  contactId: 'c',
  date: '2026-11-25',
  ticketNo: 'A-14',
  dueKey: 600,
  status: s,
);

void main() {
  testWidgets('only the ticket in the room wears the brand gradient badge', (
    WidgetTester tester,
  ) async {
    await pumpComponent(tester, TicketNumberMark(ticket: _ticket(TicketStatus.inRoom)));
    expect(find.byType(AppGradientBadge), findsOneWidget);
    expect(find.text('A-14'), findsOneWidget);

    await pumpComponent(tester, TicketNumberMark(ticket: _ticket(TicketStatus.waiting)));
    expect(find.byType(AppGradientBadge), findsNothing);
    expect(find.text('A-14'), findsOneWidget);
  });
}
