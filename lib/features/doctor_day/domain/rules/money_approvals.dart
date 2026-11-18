import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/entities/money_task.dart';

export 'package:synapse/features/doctor_day/domain/entities/money_task.dart' show MoneyAsk;

/// Which approvals a member without billing.refund / billing.void / billing.collect needs for one
/// money choice. Pure; [SettleMoneyUsecase] writes the same rows (by [MoneyRowIds]), so each refund,
/// void and deposit finds its approval.
abstract class MoneyApprovals {
  static List<MoneyAsk> asks({
    required PaidVisit paid,
    required MoneyChoice choice,
    required bool canRefund,
    required bool canVoid,
    required MoneyRowIds ids,
    bool canCollect = true,
    int differenceMinor = 0,
  }) {
    final List<MoneyAsk> out = <MoneyAsk>[];
    if (!canRefund) {
      for (final PaidPayment p in paid.payments) {
        if (p.netMinor > 0) {
          out.add(
            MoneyAsk(
              kind: ApprovalKind.refund,
              entity: 'payments',
              entityId: p.id,
              amountMinor: p.netMinor,
            ),
          );
        }
      }
    }
    if (!canVoid) {
      for (final String id in paid.invoiceIds) {
        // The server wants an amount on a void request: what was paid on the bill.
        int paidOnIt = 0;
        for (final PaidPayment p in paid.payments) {
          if (p.invoiceId == id) {
            paidOnIt += p.amountMinor;
          }
        }
        out.add(
          MoneyAsk(
            kind: ApprovalKind.voidBill,
            entity: 'invoices',
            entityId: id,
            amountMinor: paidOnIt,
          ),
        );
      }
    }
    if (!canRefund && choice == MoneyChoice.refundDifference) {
      int left = differenceMinor;
      for (final PaidPayment p in paid.payments) {
        final int take = left < p.netMinor ? left : p.netMinor;
        if (take <= 0) {
          continue;
        }
        out.add(
          MoneyAsk(
            kind: ApprovalKind.refund,
            entity: 'payments',
            entityId: ids.creditOf(p.id),
            amountMinor: take,
          ),
        );
        left -= take;
      }
    }
    if (!canCollect && choice == MoneyChoice.collectDifference && differenceMinor > 0) {
      out.add(
        MoneyAsk(
          kind: ApprovalKind.collect,
          entity: 'payments',
          entityId: ids.deposit,
          amountMinor: differenceMinor,
        ),
      );
    }
    return out;
  }
}
