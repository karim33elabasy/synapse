import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/payout_cubit.dart';

/// QA fix B (F17/F24): a member who cannot see doctors' earnings pays against a pay order. The balance is not on
/// this PC, so the order is what may be paid and only the part above it is an advance (which asks for approval).
PayoutCubit _cubit({int? orderMinor, bool canManage = false, required List<DoctorMoney> written}) =>
    PayoutCubit(
      doctorId: 'd1',
      branchId: 'b1',
      today: '2026-12-10',
      orderMinor: orderMinor,
      canManage: canManage,
      sources: PayoutSources(
        // No statement rows reach this PC: the balance reads as nothing.
        statement: (String upTo) => Stream<Statement?>.value(null),
        plans: Stream<List<PayPlan>>.value(const <PayPlan>[]),
        openDay: Stream<CashDayView?>.value(null),
        accounts: Stream<List<CashAccount>>.value(const <CashAccount>[]),
        record: (DoctorMoney m) async {
          written.add(m);
          return Right<Failure, String>(m.id);
        },
      ),
    );

void main() {
  test('paying the order: the whole order is the payout, no advance, no approval needed', () async {
    final PayoutCubit c = _cubit(orderMinor: 50000, written: <DoctorMoney>[])..start();
    await Future<void>.delayed(Duration.zero);
    c
      ..setUpTo('2026-12-09')
      ..setAmount(50000);
    expect(c.dueMinor, 50000);
    expect(c.payoutPart, 50000);
    expect(c.advancePart, 0);
    expect(c.needsApproval, isFalse);
    await c.close();
  });

  test('above the order the rest is an advance and needs a manager', () async {
    final PayoutCubit c = _cubit(orderMinor: 50000, written: <DoctorMoney>[])..start();
    await Future<void>.delayed(Duration.zero);
    c.setAmount(70000);
    expect(c.payoutPart, 50000);
    expect(c.advancePart, 20000);
    expect(c.needsApproval, isTrue);
    await c.close();
  });

  test('the amount starts at the order', () async {
    final PayoutCubit c = _cubit(orderMinor: 12500, written: <DoctorMoney>[])..start();
    await Future<void>.delayed(Duration.zero);
    expect(c.state.amountMinor, 12500);
    await c.close();
  });
}
