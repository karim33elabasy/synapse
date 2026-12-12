import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/doctor_pay/data/local_doctor_pay_datasource.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_inputs.dart';

void main() {
  test("the server's unpaid line (a doctor's own PC) owes the invoice's unpaid part", () {
    final OwedLine? o = LocalDoctorPayDatasource.owedLineOf(<String, Object?>{
      'id': 'l1',
      'invoice_id': 'i1',
      'doctor_id': 'd1',
      'qty': 1,
      'unit_price_minor': 60000,
      'total_minor': 60000,
      'inv_branch': 'b1',
      'inv_issued': '2026-12-01T10:00:00Z',
      'inv_total': 100000,
      'inv_paid': 25000,
    });
    expect(o, isNotNull);
    expect(o!.owedMinor, 45000);
    expect(o.invoice.branchId, 'b1');
  });

  test('a fully paid invoice owes nothing', () {
    expect(
      LocalDoctorPayDatasource.owedLineOf(<String, Object?>{
        'id': 'l1',
        'invoice_id': 'i1',
        'total_minor': 100,
        'inv_total': 100,
        'inv_paid': 100,
      }),
      isNull,
    );
  });
}
