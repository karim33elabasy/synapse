import 'package:equatable/equatable.dart';
import 'package:synapse/features/billing/domain/rules/money_rules.dart';

/// How a payment method behaves; slice 006 totals cash by [cash] whatever the clinic calls it.
enum PaymentMethodKind { cash, card, transfer, wallet, other }

class PaymentMethodEntity extends Equatable {
  const PaymentMethodEntity({
    required this.id,
    required this.code,
    required this.kind,
    required this.nameAr,
    required this.nameEn,
    required this.needsReference,
    required this.sort,
    required this.isActive,
    this.destAccountId,
  });

  final String id;
  final String code;
  final PaymentMethodKind kind;

  /// The money account a non-cash method pays into (specs/012 R9); null for cash (the drawer of the
  /// PC that takes it) and for a method whose account is not chosen yet.
  final String? destAccountId;

  /// Empty for a starting method the owner never renamed: the screen shows the glossary text.
  final String nameAr;
  final String nameEn;
  final bool needsReference;
  final int sort;
  final bool isActive;

  bool get isSystem => !code.startsWith('c_');

  String? nameFor(String languageCode) {
    final String v = languageCode == 'ar' ? nameAr : nameEn;
    return v.isEmpty ? null : v;
  }

  @override
  List<Object?> get props => <Object?>[
    id,
    code,
    kind,
    nameAr,
    nameEn,
    needsReference,
    sort,
    isActive,
    destAccountId,
  ];
}

enum PriceSource { rule, typed, edited }

class InvoiceLineEntity extends Equatable {
  const InvoiceLineEntity({
    required this.id,
    required this.invoiceId,
    required this.itemId,
    required this.description,
    required this.qty,
    required this.site,
    required this.listPriceMinor,
    required this.unitPriceMinor,
    required this.priceSource,
    required this.discountMinor,
    required this.discountReasonText,
    required this.invoiceDiscountShareMinor,
    required this.totalMinor,
    required this.sort,
  });

  final String id;
  final String invoiceId;
  final String? itemId;
  final String description;
  final int qty;
  final String? site;
  final int? listPriceMinor;
  final int unitPriceMinor;
  final PriceSource priceSource;
  final int discountMinor;
  final String? discountReasonText;
  final int invoiceDiscountShareMinor;
  final int totalMinor;
  final int sort;

  @override
  List<Object?> get props => <Object?>[
    id,
    invoiceId,
    itemId,
    description,
    qty,
    site,
    listPriceMinor,
    unitPriceMinor,
    priceSource,
    discountMinor,
    discountReasonText,
    invoiceDiscountShareMinor,
    totalMinor,
    sort,
  ];
}

class InvoiceEntity extends Equatable {
  const InvoiceEntity({
    required this.id,
    required this.number,
    required this.contactId,
    required this.branchId,
    required this.doctorId,
    required this.visitId,
    required this.appointmentId,
    required this.currency,
    required this.subtotalMinor,
    required this.lineDiscountMinor,
    required this.invoiceDiscountMinor,
    required this.invoiceDiscountReasonText,
    required this.totalMinor,
    required this.issuedAt,
    required this.paidNetMinor,
    required this.voided,
    this.voidReasonText,
    this.lines = const <InvoiceLineEntity>[],
  });

  final String id;
  final String number;
  final String contactId;
  final String branchId;
  final String? doctorId;
  final String? visitId;
  final String? appointmentId;
  final String currency;
  final int subtotalMinor;
  final int lineDiscountMinor;
  final int invoiceDiscountMinor;
  final String? invoiceDiscountReasonText;
  final int totalMinor;
  final DateTime issuedAt;

  /// Payments and credit used on it, minus refunds.
  final int paidNetMinor;
  final bool voided;
  final String? voidReasonText;
  final List<InvoiceLineEntity> lines;

  InvoiceStatus get status =>
      InvoiceStates.of(totalMinor: totalMinor, paidNetMinor: paidNetMinor, voided: voided);

  /// What is still owed on it; 0 for a void or paid invoice.
  int get owedMinor => voided ? 0 : (totalMinor - paidNetMinor).clamp(0, totalMinor);

  @override
  List<Object?> get props => <Object?>[
    id,
    number,
    contactId,
    branchId,
    doctorId,
    visitId,
    appointmentId,
    currency,
    subtotalMinor,
    lineDiscountMinor,
    invoiceDiscountMinor,
    invoiceDiscountReasonText,
    totalMinor,
    issuedAt,
    paidNetMinor,
    voided,
    voidReasonText,
    lines,
  ];
}

enum PaymentKind { payment, deposit, refund, creditUse, openingBalance }

class PaymentEntity extends Equatable {
  const PaymentEntity({
    required this.id,
    required this.receiptNo,
    required this.groupId,
    required this.kind,
    required this.contactId,
    required this.invoiceId,
    required this.methodId,
    required this.reversesPaymentId,
    required this.amountMinor,
    required this.currency,
    required this.reference,
    required this.reasonText,
    required this.receivedBy,
    required this.paidAt,
    this.accountId,
  });

  final String id;
  final String receiptNo;
  final String groupId;
  final PaymentKind kind;
  final String contactId;
  final String? invoiceId;
  final String? methodId;
  final String? reversesPaymentId;
  final int amountMinor;
  final String currency;
  final String? reference;
  final String? reasonText;
  final String receivedBy;
  final DateTime paidAt;

  /// The account the money went to, snapshotted at collection (null for cash and older rows).
  final String? accountId;

  @override
  List<Object?> get props => <Object?>[
    id,
    receiptNo,
    groupId,
    kind,
    contactId,
    invoiceId,
    methodId,
    reversesPaymentId,
    amountMinor,
    currency,
    reference,
    reasonText,
    receivedBy,
    paidAt,
    accountId,
  ];
}

/// A patient's balance: positive owes, negative is credit. Derived, never stored.
class PatientBalance extends Equatable {
  const PatientBalance(this.owedMinor);

  final int owedMinor;

  int get oweMinor => owedMinor > 0 ? owedMinor : 0;
  int get creditMinor => owedMinor < 0 ? -owedMinor : 0;

  @override
  List<Object?> get props => <Object?>[owedMinor];
}

/// What the money tab shows for a patient: balance, invoices (newest first) and payments (newest first).
class PatientMoney extends Equatable {
  const PatientMoney({required this.balance, required this.invoices, required this.payments});

  final PatientBalance balance;
  final List<InvoiceEntity> invoices;
  final List<PaymentEntity> payments;

  @override
  List<Object?> get props => <Object?>[balance, invoices, payments];
}

enum ReviewRule {
  overDiscountLimit,
  noPermission,
  memberDisabled,
  overRefund,
  voidWithPayments,
  licenceExpired,
  totalsMismatch,
  lateEntry,
  cashDifference,
  expectedMismatch,
  approvalInvalid,

  /// A non-cash payment whose account is not where its method pays (specs/012 R9).
  paymentAccountMismatch,

  /// Stamped earlier than an entry this PC sent before it: the clock was set back (review D item 23).
  clockBackdated,

  /// Stamped after it reached the server: the PC's clock was ahead (review D item 23).
  clockFuture,

  /// A doctor payout above the role's limit (the server keeps it and flags it).
  overPayoutLimit,

  /// A doctor payout by a member who may not see doctors' earnings, with no open pay order for that doctor.
  noPayOrder,

  /// Paid from an account the person may not use.
  accountNotAllowed,

  /// A reversal that does not match the entry it reverses.
  badReversal,

  /// An expense above the role's limit.
  overExpenseLimit,

  /// An instalment collected twice (two PCs offline): the second payment is kept as credit and waits for the owner.
  instalmentDouble,
}

class ReviewFlagEntity extends Equatable {
  const ReviewFlagEntity({
    required this.id,
    required this.entity,
    required this.entityId,
    required this.rule,
    required this.details,
    required this.status,
    required this.createdAt,
    this.reason,
    this.label = '',
    this.amountMinor = 0,
    this.memberName = '',
    this.decidedBy,
  });

  final String id;

  /// `invoices`, `invoice_voids` or `payments`.
  final String entity;
  final String entityId;
  final ReviewRule rule;
  final Map<String, dynamic> details;

  /// `open`, `accepted` or `reversed`.
  final String status;
  final DateTime createdAt;
  final String? reason;

  /// The number of the money row (`CAI-A-I000012`), its amount in minor units, and who made it.
  final String label;
  final int amountMinor;
  final String memberName;

  bool get isOpen => status == 'open';

  /// The member who decided it (null while open).
  final String? decidedBy;

  /// The owner decided an entry they made themselves (allowed for the owner only): the log says so.
  bool get decidedBySamePerson => !isOpen && decidedBy != null && decidedBy == authorId;

  /// Whole days the entry has been open (or waited before it was decided), at [now].
  int ageDays(DateTime now) => now.difference(createdAt).inDays;

  /// Whether "Reverse" can be offered: only money rows have something to reverse (an invoice, a void, a payment, a
  /// cash transfer), and a held row is rejected instead. A day's closing difference (`cash_day_closings`) has no
  /// reversal: it is settled by Accept with a reason, or by recording the found or missing money (QA2 F59).
  bool get canReverse =>
      held ||
      const <String>{'invoices', 'invoice_voids', 'payments', 'cash_transfers'}.contains(entity);

  /// Readiness D2: the row is on hold (not in any total) until it is accepted; rejecting it keeps it
  /// out for good. Set by the server on `no_permission` / `member_disabled` flags.
  bool get held => details['held'] == true;

  /// The member who made the flagged entry (null when the server did not say).
  String? get authorId => details['member_id'] is String ? details['member_id'] as String : null;

  @override
  List<Object?> get props => <Object?>[
    id,
    entity,
    entityId,
    rule,
    details,
    status,
    createdAt,
    reason,
    decidedBy,
  ];
}

/// The clinic's money settings with their defaults (specs/005 data-model §1).
class MoneySettings extends Equatable {
  const MoneySettings({
    this.feeDueOnArrival = false,
    this.askCollectOnArrival = true,
    this.printSlipOnArrival = false,
    this.roundMinor = 100,
    this.paperA4 = false,
    this.copies = 1,
    this.headerAr = '',
    this.headerEn = '',
    this.footerAr = '',
    this.footerEn = '',
    this.showBalance = true,
    this.showListPrice = false,
    this.oldDuesAtCheckout = true,
    this.feeDueSaved = false,
  });

  final bool feeDueOnArrival;

  /// Whether the clinic has saved "when the patient pays" at all (the setup guide pre-selects the
  /// recommended answer until it has). Read only; [toJson] always writes `fee_due`.
  final bool feeDueSaved;
  final bool askCollectOnArrival;
  final bool printSlipOnArrival;
  final int roundMinor;
  final bool paperA4;
  final int copies;
  final String headerAr;
  final String headerEn;
  final String footerAr;
  final String footerEn;
  final bool showBalance;
  final bool showListPrice;

  /// At checkout, what the patient owes from earlier visits is added to today's payment (the
  /// receptionist can untick it).
  final bool oldDuesAtCheckout;

  /// Reads the `money` object of `organizations.settings`; any missing key keeps its default.
  /// [currencyExponent]: decimals of the clinic currency, which sets the default rounding step.
  factory MoneySettings.fromJson(Map<String, dynamic>? json, {required int currencyExponent}) {
    final Map<String, dynamic> m = json ?? const <String, dynamic>{};
    Map<String, dynamic> lang(Object? v) =>
        v is Map<String, dynamic> ? v : const <String, dynamic>{};
    final int defaultRound = currencyExponent == 2 ? 100 : 1;
    return MoneySettings(
      feeDueOnArrival: m['fee_due'] == 'on_arrival',
      askCollectOnArrival: m['ask_collect_on_arrival'] as bool? ?? true,
      printSlipOnArrival: m['print_slip_on_arrival'] as bool? ?? false,
      roundMinor: (m['round_minor'] as num?)?.toInt() ?? defaultRound,
      paperA4: m['paper'] == 'A4',
      copies: (m['copies'] as num?)?.toInt() ?? 1,
      headerAr: lang(m['receipt_header'])['ar'] as String? ?? '',
      headerEn: lang(m['receipt_header'])['en'] as String? ?? '',
      footerAr: lang(m['receipt_footer'])['ar'] as String? ?? '',
      footerEn: lang(m['receipt_footer'])['en'] as String? ?? '',
      showBalance: m['show_balance'] as bool? ?? true,
      showListPrice: m['show_list_price'] as bool? ?? false,
      oldDuesAtCheckout: m['old_dues_at_checkout'] as bool? ?? true,
      feeDueSaved: m['fee_due'] is String,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'fee_due': feeDueOnArrival ? 'on_arrival' : 'on_visit',
    'ask_collect_on_arrival': askCollectOnArrival,
    'print_slip_on_arrival': printSlipOnArrival,
    'round_minor': roundMinor,
    'paper': paperA4 ? 'A4' : 'A5',
    'copies': copies,
    'receipt_header': <String, String>{'ar': headerAr, 'en': headerEn},
    'receipt_footer': <String, String>{'ar': footerAr, 'en': footerEn},
    'show_balance': showBalance,
    'show_list_price': showListPrice,
    'old_dues_at_checkout': oldDuesAtCheckout,
  };

  MoneySettings copyWith({
    bool? feeDueOnArrival,
    bool? askCollectOnArrival,
    bool? printSlipOnArrival,
    int? roundMinor,
    bool? paperA4,
    int? copies,
    String? headerAr,
    String? headerEn,
    String? footerAr,
    String? footerEn,
    bool? showBalance,
    bool? showListPrice,
    bool? oldDuesAtCheckout,
  }) => MoneySettings(
    feeDueOnArrival: feeDueOnArrival ?? this.feeDueOnArrival,
    askCollectOnArrival: askCollectOnArrival ?? this.askCollectOnArrival,
    printSlipOnArrival: printSlipOnArrival ?? this.printSlipOnArrival,
    roundMinor: roundMinor ?? this.roundMinor,
    paperA4: paperA4 ?? this.paperA4,
    copies: copies ?? this.copies,
    headerAr: headerAr ?? this.headerAr,
    headerEn: headerEn ?? this.headerEn,
    footerAr: footerAr ?? this.footerAr,
    footerEn: footerEn ?? this.footerEn,
    showBalance: showBalance ?? this.showBalance,
    showListPrice: showListPrice ?? this.showListPrice,
    oldDuesAtCheckout: oldDuesAtCheckout ?? this.oldDuesAtCheckout,
    feeDueSaved: feeDueSaved,
  );

  @override
  List<Object?> get props => <Object?>[
    feeDueOnArrival,
    askCollectOnArrival,
    printSlipOnArrival,
    roundMinor,
    paperA4,
    copies,
    headerAr,
    headerEn,
    footerAr,
    footerEn,
    showBalance,
    showListPrice,
    oldDuesAtCheckout,
    feeDueSaved,
  ];
}

/// One service line as printed on a receipt.
class ReceiptLine extends Equatable {
  const ReceiptLine({
    required this.description,
    required this.qty,
    required this.unitMinor,
    required this.listMinor,
    required this.discountMinor,
    required this.totalMinor,
    this.site,
  });

  final String description;
  final int qty;
  final int unitMinor;
  final int? listMinor;
  final int discountMinor;
  final int totalMinor;
  final String? site;

  @override
  List<Object?> get props => <Object?>[
    description,
    qty,
    unitMinor,
    listMinor,
    discountMinor,
    totalMinor,
    site,
  ];
}

/// Money taken on a receipt: one row per method used (payments, deposits, refunds).
class ReceiptPayment extends Equatable {
  const ReceiptPayment({
    required this.kind,
    required this.amountMinor,
    required this.method,
    this.reference,
    this.reasonText,
  });

  final PaymentKind kind;
  final int amountMinor;

  /// The payment method as a payment-method entity code; resolved to words when printed.
  final PaymentMethodEntity? method;
  final String? reference;
  final String? reasonText;

  @override
  List<Object?> get props => <Object?>[kind, amountMinor, method, reference, reasonText];
}

/// A bill of an earlier visit paid on this receipt (old dues collected at checkout).
class ReceiptEarlierBill extends Equatable {
  const ReceiptEarlierBill({required this.number, required this.issuedAt, required this.paidMinor});

  final String number;
  final DateTime issuedAt;

  /// What this receipt paid on it.
  final int paidMinor;

  @override
  List<Object?> get props => <Object?>[number, issuedAt, paidMinor];
}

/// Everything a receipt prints (specs/005 ui-contract "Documents"), read from this PC.
class ReceiptEntity extends Equatable {
  const ReceiptEntity({
    required this.receiptNo,
    required this.issuedAt,
    required this.currency,
    required this.clinicName,
    required this.branchName,
    required this.patientName,
    required this.patientCode,
    required this.lines,
    required this.payments,
    required this.subtotalMinor,
    required this.lineDiscountMinor,
    required this.invoiceDiscountMinor,
    required this.invoiceDiscountReason,
    required this.totalMinor,
    required this.paidNowMinor,
    required this.balanceMinor,
    required this.receivedBy,
    required this.settings,
    this.phone,
    this.addressAr,
    this.addressEn,
    this.invoiceNumbers = const <String>[],
    this.earlierBills = const <ReceiptEarlierBill>[],
    this.logo,
  });

  final String receiptNo;
  final DateTime issuedAt;
  final String currency;
  final String clinicName;
  final String branchName;
  final String patientName;
  final String patientCode;
  final List<ReceiptLine> lines;
  final List<ReceiptPayment> payments;
  final List<String> invoiceNumbers;

  /// Bills of earlier visits paid together with today's (not in [lines] or the totals above them).
  final List<ReceiptEarlierBill> earlierBills;
  final int subtotalMinor;
  final int lineDiscountMinor;
  final int invoiceDiscountMinor;
  final String? invoiceDiscountReason;
  final int totalMinor;
  final int paidNowMinor;

  /// What the patient owes now (negative: in credit).
  final int balanceMinor;
  final String receivedBy;
  final MoneySettings settings;
  final String? phone;
  final String? addressAr;
  final String? addressEn;

  /// PNG or JPEG bytes of the clinic logo, when it has been downloaded to this PC.
  final List<int>? logo;

  /// The same receipt with the logo this PC has cached (the repository adds it).
  ReceiptEntity withLogo(List<int>? bytes) => ReceiptEntity(
    receiptNo: receiptNo,
    issuedAt: issuedAt,
    currency: currency,
    clinicName: clinicName,
    branchName: branchName,
    patientName: patientName,
    patientCode: patientCode,
    lines: lines,
    payments: payments,
    subtotalMinor: subtotalMinor,
    lineDiscountMinor: lineDiscountMinor,
    invoiceDiscountMinor: invoiceDiscountMinor,
    invoiceDiscountReason: invoiceDiscountReason,
    totalMinor: totalMinor,
    paidNowMinor: paidNowMinor,
    balanceMinor: balanceMinor,
    receivedBy: receivedBy,
    settings: settings,
    phone: phone,
    addressAr: addressAr,
    addressEn: addressEn,
    invoiceNumbers: invoiceNumbers,
    earlierBills: earlierBills,
    logo: bytes,
  );

  bool get isRefund => payments.any((ReceiptPayment p) => p.kind == PaymentKind.refund);
  bool get isDepositOnly =>
      lines.isEmpty &&
      payments.isNotEmpty &&
      payments.every((ReceiptPayment p) => p.kind == PaymentKind.deposit);

  @override
  List<Object?> get props => <Object?>[
    receiptNo,
    issuedAt,
    currency,
    clinicName,
    branchName,
    patientName,
    patientCode,
    lines,
    payments,
    invoiceNumbers,
    earlierBills,
    subtotalMinor,
    lineDiscountMinor,
    invoiceDiscountMinor,
    invoiceDiscountReason,
    totalMinor,
    paidNowMinor,
    balanceMinor,
    receivedBy,
    settings,
    phone,
    addressAr,
    addressEn,
    logo,
  ];
}

/// A role's money permissions and discount limit (specs/005 research R15).
class RoleMoney extends Equatable {
  const RoleMoney({
    required this.roleId,
    required this.key,
    required this.permissions,
    required this.maxDiscountPct,
    this.maxExpenseMinor,
  });

  final String roleId;

  /// `owner` or `receptionist`.
  final String key;

  /// The money permission keys this role holds (`visits.record`, `billing.collect`, ...).
  final Set<String> permissions;

  /// Null means no limit.
  final int? maxDiscountPct;

  /// The most per expense without approval (specs/014); null or 0 means no limit.
  final int? maxExpenseMinor;

  bool has(String permission) => permissions.contains(permission);

  @override
  List<Object?> get props => <Object?>[roleId, key, permissions, maxDiscountPct, maxExpenseMinor];
}

/// A diagnosis of the clinic's list (catalog item of kind `diagnosis`).
class DiagnosisItem extends Equatable {
  const DiagnosisItem({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.fallback,
    required this.isActive,
  });

  final String id;
  final String nameAr;
  final String nameEn;

  /// The stored name, shown when neither language has its own.
  final String fallback;
  final bool isActive;

  String nameFor(String languageCode) {
    final String own = languageCode == 'ar' ? nameAr : nameEn;
    return own.isNotEmpty
        ? own
        : (nameEn.isNotEmpty ? nameEn : (nameAr.isNotEmpty ? nameAr : fallback));
  }

  @override
  List<Object?> get props => <Object?>[id, nameAr, nameEn, fallback, isActive];
}

/// A diagnosis offered at checkout: a catalog item of kind `diagnosis` and its specialty.
class DiagnosisOption extends Equatable {
  const DiagnosisOption({required this.id, required this.name, this.departmentId});

  final String id;
  final String name;
  final String? departmentId;

  @override
  List<Object?> get props => <Object?>[id, name, departmentId];
}

/// A diagnosis the patient was given, for the profile: its name and the last visit that recorded it.
class PatientDiagnosis extends Equatable {
  const PatientDiagnosis({required this.name, required this.lastAt});

  final String name;
  final DateTime? lastAt;

  @override
  List<Object?> get props => <Object?>[name, lastAt];
}

/// A service the doctor recorded on a visit (before reception issued the invoice).
class RecordedService extends Equatable {
  const RecordedService({required this.itemId, this.qty = 1, this.site = ''});

  final String itemId;
  final int qty;

  /// Teeth or area, as the doctor wrote it.
  final String site;

  /// One line per service: quantities added, sites joined (the checkout ticks a service once).
  static List<RecordedService> merge(List<RecordedService> rows) {
    final Map<String, RecordedService> by = <String, RecordedService>{};
    for (final RecordedService r in rows) {
      final RecordedService? had = by[r.itemId];
      by[r.itemId] = had == null
          ? r
          : RecordedService(
              itemId: r.itemId,
              qty: had.qty + r.qty,
              site: <String>[had.site, r.site].where((String x) => x.isNotEmpty).join(', '),
            );
    }
    return by.values.toList();
  }

  @override
  List<Object?> get props => <Object?>[itemId, qty, site];
}
