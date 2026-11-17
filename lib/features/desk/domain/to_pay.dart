import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/desk/domain/do_now.dart';

class ToPayRow {
  const ToPayRow({
    required this.visitId,
    required this.patientName,
    required this.balance,
    this.endedAt,
  });

  final String visitId;
  final String patientName;
  final num balance;
  final DateTime? endedAt;
}

/// Visits with items and an invoice missing or a balance above zero (data-model "To pay").
List<ToPayRow> toPay(DeskSnapshot s) => <ToPayRow>[
  for (final UnpaidVisit v in toPayVisits(s))
    ToPayRow(
      visitId: v.visitId,
      patientName: v.patientName,
      balance: v.hasInvoice ? v.balance : v.total,
      endedAt: v.endedAt,
    ),
];
