import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/vendors/domain/vendor_entities.dart';
import 'package:synapse/features/vendors/domain/vendor_statement.dart';

void main() {
  final DateTime t = DateTime.utc(2026, 12, 1, 9);
  VendorBill bill(String id, int minor, String day) => VendorBill(
    id: id,
    vendorId: 'v',
    branchId: 'b',
    amountMinor: minor,
    billedOn: day,
    createdAt: t,
  );
  VendorPayment pay(String id, int minor, String day, {bool balance = true}) => VendorPayment(
    id: id,
    vendorId: 'v',
    amountMinor: minor,
    spentAt: day,
    createdAt: t,
    paysBalance: balance,
  );

  test('a part payment settles the oldest bill first and leaves the rest owed', () {
    final VendorStatement s = VendorStatement.build(
      <VendorBill>[bill('a', 50000, '2026-11-01'), bill('b', 30000, '2026-11-10')],
      <VendorPayment>[pay('p', 60000, '2026-11-20')],
    );
    expect(s.totals.billedMinor, 80000);
    expect(s.totals.paidMinor, 60000);
    expect(s.totals.owedMinor, 20000);
    expect(s.entries.last.balanceMinor, 20000);
    final VendorEntry a = s.entries.firstWhere((VendorEntry e) => e.id == 'a');
    final VendorEntry b = s.entries.firstWhere((VendorEntry e) => e.id == 'b');
    expect(a.settled, isTrue);
    expect(b.settled, isFalse);
    expect(s.totals.oldestUnpaidOn, '2026-11-10');
  });

  test('a purchase paid on the spot never changes what is owed', () {
    final VendorStatement s = VendorStatement.build(
      <VendorBill>[bill('a', 10000, '2026-11-01')],
      <VendorPayment>[pay('x', 7000, '2026-11-02', balance: false)],
    );
    expect(s.totals.owedMinor, 10000);
    expect(s.totals.boughtMinor, 7000);
  });
}
