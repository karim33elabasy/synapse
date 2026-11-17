import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/desk/domain/to_pay.dart';

import 'desk_fixtures.dart';

void main() {
  UnpaidVisit v(String id, {num total = 100, num paid = 0, bool inv = false}) => UnpaidVisit(
    visitId: id,
    contactId: 'c',
    doctorId: 'd1',
    patientName: id,
    total: total,
    paid: paid,
    hasInvoice: inv,
  );

  test(
    'missing invoice owes the total; a balance owes the rest; paid and empty visits are left out',
    () {
      final List<ToPayRow> rows = toPay(
        snap(
          unpaid: [
            v('none'),
            v('part', inv: true, paid: 30),
            v('paid', inv: true, paid: 100),
            v('noitems', total: 0),
          ],
        ),
      );
      expect(rows.map((ToPayRow r) => r.visitId), ['none', 'part']);
      expect(rows.map((ToPayRow r) => r.balance), [100, 70]);
    },
  );

  test('the step follows who records the services', () {
    const UnpaidVisit out = UnpaidVisit(
      visitId: '',
      appointmentId: 'a1',
      recorded: false,
      contactId: 'c',
      doctorId: 'd1',
      patientName: 'Out',
      total: 0,
    );
    // Reception records everything: one "Checkout" button from the moment the patient is out.
    final ToPayRow reception = toPay(snap(unpaid: [out])).single;
    expect(reception.step, ToPayStep.checkout);
    expect(reception.key, 'a1');
    expect(reception.appointmentId, 'a1');

    // The doctor records: reception waits, then collects once the visit is billed.
    String doctorRecords(String _) => kWorkModeDoctorRecords;
    expect(
      toPay(snap(unpaid: [out]), workModeOf: doctorRecords).single.step,
      ToPayStep.waitingDoctor,
    );
    final ToPayRow billed = toPay(
      snap(unpaid: [v('v9', inv: true, paid: 30)]),
      workModeOf: doctorRecords,
    ).single;
    expect(billed.step, ToPayStep.collect);
    expect(billed.balance, 70);
  });
}
