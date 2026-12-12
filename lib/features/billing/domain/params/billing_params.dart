import 'package:equatable/equatable.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/features/billing/domain/rules/discount_math.dart';

/// One service ticked for a visit, with the price the receptionist ends up charging.
class VisitLineParams extends Equatable {
  const VisitLineParams({
    required this.itemId,
    required this.description,
    required this.qty,
    required this.unitPriceMinor,
    this.listPriceMinor,
    this.site,
    this.notes,
    this.discount,
    this.discountReasonCode,
    this.discountReasonText,
    this.assistantId,
  });

  final String itemId;

  /// The service name as printed (screen language when it is saved).
  final String description;
  final int qty;

  /// What is charged for one; the price list's price is [listPriceMinor] (null when there was none).
  final int unitPriceMinor;
  final int? listPriceMinor;
  final String? site;
  final String? notes;
  final DiscountSpec? discount;
  final String? discountReasonCode;
  final String? discountReasonText;

  /// The doctor who assisted on this line (specs/015 T057); earns by their own plan.
  final String? assistantId;

  @override
  List<Object?> get props => <Object?>[
    assistantId,
    itemId,
    description,
    qty,
    unitPriceMinor,
    listPriceMinor,
    site,
    notes,
    discount,
    discountReasonCode,
    discountReasonText,
  ];
}

/// Money taken together with the visit.
class CollectPart extends Equatable {
  const CollectPart({
    required this.amountMinor,
    required this.methodId,
    this.reference,
    this.useCreditMinor = 0,
    this.includeOldDues = false,
  });

  final int amountMinor;
  final String methodId;

  /// The payment also covers the patient's open invoices of earlier visits (oldest first), not only
  /// the ones of this visit.
  final bool includeOldDues;
  final String? reference;
  final int useCreditMinor;

  @override
  List<Object?> get props => <Object?>[
    amountMinor,
    methodId,
    reference,
    useCreditMinor,
    includeOldDues,
  ];
}

class RecordVisitParams extends Equatable {
  const RecordVisitParams({
    required this.contactId,
    required this.doctorId,
    required this.branchId,
    required this.lines,
    required this.roundMinor,
    this.appointmentId,
    this.diagnosisItemIds = const <String>[],
    this.notes,
    this.invoiceDiscount,
    this.invoiceDiscountReasonCode,
    this.invoiceDiscountReasonText,
    this.collect,
    this.maxDiscountPct,
    this.followUpDays,
    this.followUpFee,
    this.allowNoServices = false,
    this.keepBilled = false,
    this.invoiceId,
    this.approvalId,
    this.clinical = true,
    this.issue = true,
  });

  final String contactId;
  final String doctorId;
  final String branchId;
  final String? appointmentId;
  final List<VisitLineParams> lines;

  /// False when the member issues the invoice with billing.issue only (readiness D3): the visit's
  /// notes, diagnoses and follow-up grant are left as they are.
  final bool clinical;

  /// False when the member records the visit without billing.issue (a doctor or room assistant by
  /// default): the visit and its services are saved, no invoice, void or payment is made, and
  /// reception issues the invoice later.
  final bool issue;

  /// The doctor granted a follow-up within this many days (null = none given).
  final int? followUpDays;

  /// `free` or `paid`, with [followUpDays].
  final String? followUpFee;

  /// The visit may be recorded with no service (a free follow-up): no invoice is made.
  final bool allowNoServices;

  /// What the appointment already has billed (at arrival) stays untouched; only added services are
  /// billed, on an extra invoice (specs/005 R11 with the checkout entry line).
  final bool keepBilled;
  final List<String> diagnosisItemIds;
  final String? notes;
  final DiscountSpec? invoiceDiscount;
  final String? invoiceDiscountReasonCode;
  final String? invoiceDiscountReasonText;
  final CollectPart? collect;

  /// The clinic's rounding step for percent discounts.
  final int roundMinor;

  /// The acting member's discount limit in percent; null = no limit.
  final int? maxDiscountPct;

  /// The invoice id chosen ahead of time, so an approval can name it before the bill is saved.
  final String? invoiceId;

  /// An approved discount request for [invoiceId]; the local limit check is then skipped and the id
  /// goes on the line with the largest discount (the server re-checks it).
  final String? approvalId;

  RecordVisitParams withLimit(int? maxPct) => RecordVisitParams(
    contactId: contactId,
    doctorId: doctorId,
    branchId: branchId,
    appointmentId: appointmentId,
    lines: lines,
    diagnosisItemIds: diagnosisItemIds,
    notes: notes,
    invoiceDiscount: invoiceDiscount,
    invoiceDiscountReasonCode: invoiceDiscountReasonCode,
    invoiceDiscountReasonText: invoiceDiscountReasonText,
    collect: collect,
    roundMinor: roundMinor,
    maxDiscountPct: maxPct,
    followUpDays: followUpDays,
    followUpFee: followUpFee,
    allowNoServices: allowNoServices,
    keepBilled: keepBilled,
    invoiceId: invoiceId,
    approvalId: approvalId,
    clinical: clinical,
    issue: issue,
  );

  @override
  List<Object?> get props => <Object?>[
    contactId,
    doctorId,
    branchId,
    appointmentId,
    lines,
    clinical,
    issue,
    diagnosisItemIds,
    notes,
    invoiceDiscount,
    invoiceDiscountReasonCode,
    invoiceDiscountReasonText,
    collect,
    roundMinor,
    maxDiscountPct,
    followUpDays,
    followUpFee,
    allowNoServices,
    keepBilled,
    invoiceId,
    approvalId,
  ];
}

class RecordVisitResult extends Equatable {
  const RecordVisitResult({
    required this.visitId,
    required this.invoiceIds,
    required this.totalMinor,
    required this.paidMinor,
    this.receiptNo,
  });

  final String visitId;
  final List<String> invoiceIds;
  final int totalMinor;
  final int paidMinor;
  final String? receiptNo;

  @override
  List<Object?> get props => <Object?>[visitId, invoiceIds, totalMinor, paidMinor, receiptNo];
}

/// A payment from the profile: against one invoice, or the oldest unpaid invoices first.
class CollectParams extends Equatable {
  const CollectParams({
    required this.contactId,
    required this.amountMinor,
    required this.methodId,
    this.invoiceId,
    this.reference,
    this.useCreditMinor = 0,
    this.scheduleId,
    this.scheduleSeq,
  });

  final String contactId;
  final String? invoiceId;
  final int amountMinor;
  final String methodId;
  final String? reference;
  final int useCreditMinor;

  /// An instalment collection (QA2 F53): the agreement, and the instalment the screen showed as the first open
  /// one. The money is linked to the agreement's instalments from that one on; with no invoice on the agreement
  /// it never goes to another invoice. If the instalment was already collected the write is refused.
  final String? scheduleId;
  final int? scheduleSeq;

  @override
  List<Object?> get props => <Object?>[
    contactId,
    invoiceId,
    amountMinor,
    methodId,
    reference,
    useCreditMinor,
    scheduleId,
    scheduleSeq,
  ];
}

class DepositParams extends Equatable {
  const DepositParams({
    required this.contactId,
    required this.amountMinor,
    required this.methodId,
    this.reference,
    this.id,
    this.approvalId,
    this.appointmentId,
  });

  final String contactId;
  final int amountMinor;
  final String methodId;
  final String? reference;

  /// The appointment the money is taken for (the fee on arrival; review A item 22), so its details show it.
  final String? appointmentId;

  /// The row's id, chosen ahead so an approval can name it and a second run writes nothing. Null
  /// makes a new one.
  final String? id;

  /// An approved `collect` request that stands in for billing.collect (the server re-checks it).
  final String? approvalId;

  @override
  List<Object?> get props => <Object?>[
    contactId,
    amountMinor,
    methodId,
    reference,
    id,
    approvalId,
    appointmentId,
  ];
}

class VoidInvoiceParams extends Equatable {
  const VoidInvoiceParams({
    required this.invoiceId,
    required this.reasonCode,
    this.reasonText,
    this.approvalId,
    this.id,
  });

  final String invoiceId;
  final String reasonCode;
  final String? reasonText;

  /// An approved void (or late change) request that lets this void through.
  final String? approvalId;

  /// The void row's id, chosen ahead so a second run writes nothing. Null makes a new one.
  final String? id;

  @override
  List<Object?> get props => <Object?>[invoiceId, reasonCode, reasonText, approvalId, id];
}

class RefundParams extends Equatable {
  const RefundParams({
    required this.paymentId,
    required this.amountMinor,
    required this.reasonCode,
    this.reasonText,
    this.toCredit = false,
    this.methodId,
    this.approvalId,
    this.creditId,
    this.id,
  });

  final String paymentId;
  final int amountMinor;
  final String reasonCode;
  final String? reasonText;

  /// True: the money stays with the clinic as the patient's credit; false: it goes back by [methodId].
  final bool toCredit;
  final String? methodId;

  /// An approved refund (or late change) request that lets this refund through.
  final String? approvalId;

  /// The id the credit row of a refund kept as credit takes, chosen ahead of time so an approval
  /// for giving part of it back can name it before it exists. Null makes a new one.
  final String? creditId;

  /// The refund row's id, chosen ahead so a second run writes nothing. Null makes a new one.
  final String? id;

  @override
  List<Object?> get props => <Object?>[
    id,
    paymentId,
    amountMinor,
    reasonCode,
    reasonText,
    toCredit,
    methodId,
    approvalId,
    creditId,
  ];
}

/// Who is acting and what they ask for: the use case checks the member's permission first.
typedef Acting<P> = ({CurrentMember? member, P params});

/// The price list's answer for one service.
class ListPrice extends Equatable {
  const ListPrice(this.minor);

  /// Null when no price is set anywhere.
  final int? minor;

  @override
  List<Object?> get props => <Object?>[minor];
}

class ListPriceParams extends Equatable {
  const ListPriceParams({required this.itemId, this.doctorId, this.branchId});

  final String itemId;
  final String? doctorId;
  final String? branchId;

  @override
  List<Object?> get props => <Object?>[itemId, doctorId, branchId];
}

/// A saved collection: its receipt number and the amount taken.
class CollectResult extends Equatable {
  const CollectResult({required this.receiptNo, required this.paidMinor});

  final String receiptNo;
  final int paidMinor;

  @override
  List<Object?> get props => <Object?>[receiptNo, paidMinor];
}

/// A payment method to add (no [id]) or change.
class SaveMethodParams extends Equatable {
  const SaveMethodParams({
    required this.kind,
    required this.nameAr,
    required this.nameEn,
    required this.needsReference,
    required this.isActive,
    this.id,
    this.code,
  });

  final String? id;
  final String kind;
  final String nameAr;
  final String nameEn;
  final bool needsReference;
  final bool isActive;

  /// A new method's code from the country's suggestions (`c_banktr`); null makes one up. When a
  /// method with this code exists it is changed instead of added.
  final String? code;

  @override
  List<Object?> get props => <Object?>[id, kind, nameAr, nameEn, needsReference, isActive, code];
}

/// Where a non-cash method's money goes (specs/012 R9): an active account that is not a drawer, or
/// null for "not chosen yet".
class SetMethodDestinationParams extends Equatable {
  const SetMethodDestinationParams({required this.methodId, required this.accountId});

  final String methodId;
  final String? accountId;

  @override
  List<Object?> get props => <Object?>[methodId, accountId];
}

class SaveRoleMoneyParams extends Equatable {
  const SaveRoleMoneyParams({required this.roleId, required this.patch});

  final String roleId;

  /// Money permission keys to booleans, and `max_discount_pct` (null clears the limit).
  final Map<String, Object?> patch;

  @override
  List<Object?> get props => <Object?>[roleId, patch];
}

class DecideFlagParams extends Equatable {
  const DecideFlagParams({
    required this.flagId,
    required this.entity,
    required this.entityId,
    required this.accept,
    this.reasonText,
    this.held = false,
  });

  final String flagId;

  /// The row is on hold on the server (readiness D2): rejecting it needs no reversing row.
  final bool held;

  /// The flagged row: `invoices`, `invoice_voids` or `payments`.
  final String entity;
  final String entityId;

  /// True accepts the entry as it is; false reverses it (needs [reasonText]).
  final bool accept;
  final String? reasonText;

  @override
  List<Object?> get props => <Object?>[flagId, entity, entityId, accept, reasonText, held];
}

class SaveDiagnosisParams extends Equatable {
  const SaveDiagnosisParams({
    this.id,
    required this.nameAr,
    required this.nameEn,
    this.isActive = true,
    this.departmentId,
  });

  final String? id;
  final String nameAr;
  final String nameEn;
  final bool isActive;

  /// The specialty a new diagnosis belongs to (the doctor's at checkout); null = the first one.
  final String? departmentId;

  @override
  List<Object?> get props => <Object?>[id, nameAr, nameEn, isActive, departmentId];
}

/// The visit whose automatic charges are asked for (phase 2 visit charge rules).
class AutoChargesParams {
  const AutoChargesParams({
    required this.doctorId,
    required this.contactId,
    required this.followUp,
    this.entryItemId,
  });

  final String doctorId;
  final String contactId;
  final bool followUp;
  final String? entryItemId;
}
