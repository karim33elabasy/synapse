import 'package:equatable/equatable.dart';
import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';

/// One manager's approval the money of a moved or sent-home patient needs (specs/007 T043): a
/// refund of one payment (or of the credit it leaves) or the void of one bill.
class MoneyAsk extends Equatable {
  const MoneyAsk({
    required this.kind,
    required this.entity,
    required this.entityId,
    this.amountMinor,
  });

  final ApprovalKind kind;

  /// `payments` or `invoices`, as the approvals name them.
  final String entity;
  final String entityId;
  final int? amountMinor;

  @override
  List<Object?> get props => <Object?>[kind, entity, entityId, amountMinor];
}

/// Which approvals a member without billing.refund / billing.void needs for one money choice.
/// Pure; [SettleMoneyUsecase] cites the same rows, so each refund and void finds its approval.
abstract class MoneyApprovals {
  /// [creditIds] are the ids the credit rows will take (payment id → credit id), needed when part
  /// of the credit is given back now ([MoneyChoice.refundDifference]).
  static List<MoneyAsk> asks({
    required PaidVisit paid,
    required MoneyChoice choice,
    required bool canRefund,
    required bool canVoid,
    int differenceMinor = 0,
    Map<String, String> creditIds = const <String, String>{},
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
        out.add(MoneyAsk(kind: ApprovalKind.voidBill, entity: 'invoices', entityId: id));
      }
    }
    if (!canRefund && choice == MoneyChoice.refundDifference) {
      int left = differenceMinor;
      for (final PaidPayment p in paid.payments) {
        final String? credit = creditIds[p.id];
        final int take = left < p.netMinor ? left : p.netMinor;
        if (credit == null || take <= 0) {
          continue;
        }
        out.add(
          MoneyAsk(
            kind: ApprovalKind.refund,
            entity: 'payments',
            entityId: credit,
            amountMinor: take,
          ),
        );
        left -= take;
      }
    }
    return out;
  }
}
