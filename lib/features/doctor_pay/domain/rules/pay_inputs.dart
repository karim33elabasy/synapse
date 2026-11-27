import 'package:equatable/equatable.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';

/// An invoice line as the calculator sees it (from `invoice_lines` and its item).
class PayLine extends Equatable {
  const PayLine({
    required this.id,
    required this.qty,
    required this.unitPriceMinor,
    required this.totalMinor,
    this.doctorId,
    this.assistantId,
    this.itemId,
    this.categoryId,
    this.discountMinor = 0,
    this.invoiceDiscountShareMinor = 0,
    this.externalCostMinor = 0,
  });

  final String id;
  final String? doctorId;
  final String? assistantId;
  final String? itemId;

  /// The item's department (service category).
  final String? categoryId;
  final int qty;
  final int unitPriceMinor;

  /// The line's own discount.
  final int discountMinor;

  /// Its part of the invoice discount.
  final int invoiceDiscountShareMinor;

  /// What the patient owes for the line: qty × unit − both discounts.
  final int totalMinor;

  /// The lab or material cost estimate (from the item's cost when the line was added).
  final int externalCostMinor;

  /// The price before any discount.
  int get grossMinor => qty * unitPriceMinor;

  @override
  List<Object?> get props => <Object?>[
    id,
    doctorId,
    assistantId,
    itemId,
    categoryId,
    qty,
    unitPriceMinor,
    discountMinor,
    invoiceDiscountShareMinor,
    totalMinor,
    externalCostMinor,
  ];
}

/// An invoice with its lines. [issuedOn] is the service date that picks the plan version.
class PayInvoice extends Equatable {
  const PayInvoice({
    required this.id,
    required this.branchId,
    required this.issuedOn,
    required this.lines,
  });

  final String id;
  final String branchId;

  /// `yyyy-MM-dd`.
  final String issuedOn;
  final List<PayLine> lines;

  @override
  List<Object?> get props => <Object?>[id, branchId, issuedOn, lines];
}

/// The money events that move a share on the collection basis. A deposit earns nothing until it
/// is used on an invoice (a credit use).
enum PayEventKind { payment, creditUse, refund }

/// A payment, credit use or refund on one invoice. [amountMinor] is the size (> 0) for all three.
class PayPayment extends Equatable {
  const PayPayment({
    required this.id,
    required this.kind,
    required this.amountMinor,
    required this.paidOn,
    this.isCard = false,
    this.reversesId,
  });

  final String id;
  final PayEventKind kind;
  final int amountMinor;

  /// The clinic day (`yyyy-MM-dd`).
  final String paidOn;

  /// Paid with a card-kind method (the card fee comes off before the percent).
  final bool isCard;

  /// A refund: the payment it gives back.
  final String? reversesId;

  @override
  List<Object?> get props => <Object?>[id, kind, amountMinor, paidOn, isCard, reversesId];
}

/// A lab bill (an expense) linked to an invoice line.
class LabBill extends Equatable {
  const LabBill({required this.id, required this.amountMinor, required this.spentOn});

  final String id;
  final int amountMinor;

  /// `yyyy-MM-dd`.
  final String spentOn;

  @override
  List<Object?> get props => <Object?>[id, amountMinor, spentOn];
}

/// A line patients still owe on (for "still to come").
class OwedLine extends Equatable {
  const OwedLine({required this.invoice, required this.line, required this.owedMinor});

  final PayInvoice invoice;
  final PayLine line;
  final int owedMinor;

  @override
  List<Object?> get props => <Object?>[invoice.id, line, owedMinor];
}

/// One line of a sample day for the plan preview.
class SampleLine extends Equatable {
  const SampleLine({
    required this.unitPriceMinor,
    this.qty = 1,
    this.itemId,
    this.categoryId,
    this.discountMinor = 0,
    this.externalCostMinor = 0,
    this.isCard = false,
  });

  final String? itemId;
  final String? categoryId;
  final int qty;
  final int unitPriceMinor;
  final int discountMinor;
  final int externalCostMinor;
  final bool isCard;

  @override
  List<Object?> get props => <Object?>[
    itemId,
    categoryId,
    qty,
    unitPriceMinor,
    discountMinor,
    externalCostMinor,
    isCard,
  ];
}

/// A made-up day for the preview: its lines, all paid in full, and the shifts attended.
class SampleDay extends Equatable {
  const SampleDay({required this.lines, this.shifts = 1, this.branchId = ''});

  final List<SampleLine> lines;
  final int shifts;
  final String branchId;

  @override
  List<Object?> get props => <Object?>[lines, shifts, branchId];
}

/// The rate picked for a line, and where it came from.
class PayRate extends Equatable {
  const PayRate(this.kind, this.value, this.source);

  final ShareKind kind;
  final int value;
  final RuleSource source;

  @override
  List<Object?> get props => <Object?>[kind, value, source];
}

/// One sample line in the preview.
class PreviewLine extends Equatable {
  const PreviewLine({
    required this.shareMinor,
    this.rate,
    this.costMinor = 0,
    this.feeMinor = 0,
    this.discountMinor = 0,
  });

  final int shareMinor;

  /// Null when nothing is earned on the line.
  final PayRate? rate;
  final int costMinor;
  final int feeMinor;
  final int discountMinor;

  @override
  List<Object?> get props => <Object?>[shareMinor, rate, costMinor, feeMinor, discountMinor];
}

/// What a plan earns on a sample day.
class PayPreview extends Equatable {
  const PayPreview({
    required this.lines,
    required this.sharesMinor,
    required this.fixedMinor,
    required this.topUpMinor,
    required this.monthlyMinor,
    this.target = false,
  });

  /// A target plan: the shares count only in the month view, above the target.
  final bool target;

  final List<PreviewLine> lines;
  final int sharesMinor;

  /// Shift or day fixed amount for the day.
  final int fixedMinor;

  /// What a shift or day guarantee adds.
  final int topUpMinor;

  /// A month's fixed amount (shown beside the day, not in it).
  final int monthlyMinor;

  int get totalMinor => (target ? 0 : sharesMinor) + fixedMinor + topUpMinor;

  @override
  List<Object?> get props => <Object?>[
    lines,
    sharesMinor,
    fixedMinor,
    topUpMinor,
    monthlyMinor,
    target,
  ];
}

/// The sample day over a month (review C item 6): the day × working days, the salary, a month
/// guarantee and a target's percent, so salary, month-guarantee and target plans can be judged.
class PayMonthPreview extends Equatable {
  const PayMonthPreview({
    required this.days,
    required this.dayMinor,
    required this.salaryMinor,
    required this.baseMinor,
    required this.targetMinor,
    required this.commissionMinor,
    required this.topUpMinor,
    required this.guaranteeMinor,
  });

  final int days;

  /// What one day earns (without a target plan's shares).
  final int dayMinor;
  final int salaryMinor;

  /// A target plan: what came in over the month (the share base) and the target.
  final int baseMinor;
  final int targetMinor;

  /// A target plan: the percent of what is above the target.
  final int commissionMinor;

  /// What a month guarantee adds.
  final int topUpMinor;
  final int guaranteeMinor;

  int get daysMinor => dayMinor * days;
  int get totalMinor => daysMinor + salaryMinor + commissionMinor + topUpMinor;

  @override
  List<Object?> get props => <Object?>[
    days,
    dayMinor,
    salaryMinor,
    baseMinor,
    targetMinor,
    commissionMinor,
    topUpMinor,
    guaranteeMinor,
  ];
}
