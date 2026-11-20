import 'package:equatable/equatable.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';

/// The rows the reports are made from, read from the synced local tables (specs/015 R8). Amounts
/// are minor units; days are clinic days (`yyyy-MM-dd`).

/// One money row as income counts it: a payment, a deposit or an opening balance (positive), or a
/// refund (negative). Moving a patient's credit onto an invoice is not income and is left out.
class PaymentFact extends Equatable {
  const PaymentFact({
    required this.id,
    required this.day,
    required this.branchId,
    required this.amountMinor,
    this.methodId,
    this.methodKind,
    this.invoiceId,
  });

  final String id;
  final String day;
  final String branchId;
  final int amountMinor;

  /// The method it was paid with (a refund: the method of the payment it reverses).
  final String? methodId;

  /// `cash`, `card`, `transfer`, `wallet`, `other`.
  final String? methodKind;

  /// The invoice it pays (a refund: the invoice of the payment it reverses); null for a deposit.
  final String? invoiceId;

  @override
  List<Object?> get props => <Object?>[
    id,
    day,
    branchId,
    amountMinor,
    methodId,
    methodKind,
    invoiceId,
  ];
}

/// One invoice line, for spreading payments over doctors and services.
class LineFact extends Equatable {
  const LineFact({
    required this.id,
    required this.invoiceId,
    required this.totalMinor,
    this.qty = 1,
    this.doctorId,
    this.itemId,
    this.categoryId,
  });

  final String id;
  final String invoiceId;
  final int totalMinor;
  final int qty;
  final String? doctorId;
  final String? itemId;
  final String? categoryId;

  @override
  List<Object?> get props => <Object?>[
    id,
    invoiceId,
    totalMinor,
    qty,
    doctorId,
    itemId,
    categoryId,
  ];
}

/// What the income report and the daily summary read: the money rows of the period, the lines of
/// the invoices they pay, and the names to show.
class IncomeData extends Equatable {
  const IncomeData({
    required this.payments,
    this.lines = const <String, List<LineFact>>{},
    this.names = const ReportNames(),
  });

  final List<PaymentFact> payments;

  /// Lines by invoice id.
  final Map<String, List<LineFact>> lines;
  final ReportNames names;

  @override
  List<Object?> get props => <Object?>[payments, lines, names];
}

/// Names by id, for the labels of grouped rows.
class ReportNames extends Equatable {
  const ReportNames({
    this.branches = const <String, ReportLabel>{},
    this.doctors = const <String, ReportLabel>{},
    this.methods = const <String, ReportLabel>{},
    this.items = const <String, ReportLabel>{},
    this.categories = const <String, ReportLabel>{},
    this.members = const <String, ReportLabel>{},
  });

  final Map<String, ReportLabel> branches;
  final Map<String, ReportLabel> doctors;
  final Map<String, ReportLabel> methods;
  final Map<String, ReportLabel> items;
  final Map<String, ReportLabel> categories;
  final Map<String, ReportLabel> members;

  @override
  List<Object?> get props => <Object?>[branches, doctors, methods, items, categories, members];
}

/// One expense (a reversal is negative).
class ExpenseFact extends Equatable {
  const ExpenseFact({
    required this.day,
    required this.branchId,
    required this.amountMinor,
    this.categoryId,
    this.category,
  });

  final String day;
  final String branchId;
  final int amountMinor;
  final String? categoryId;
  final ReportLabel? category;

  @override
  List<Object?> get props => <Object?>[day, branchId, amountMinor, categoryId, category];
}

/// One drawer's cash day. A closed day carries what its closing recorded; an open day its expected
/// cash worked out now (the same sum as `v_cash_day`).
class CashDayFact extends Equatable {
  const CashDayFact({
    required this.id,
    required this.day,
    required this.branchId,
    required this.drawer,
    required this.openingMinor,
    required this.expectedMinor,
    this.countedMinor,
    this.differenceMinor,
    this.closedAt,
    this.lateCount = 0,
  });

  final String id;
  final String day;
  final String branchId;

  /// The PC (drawer) name.
  final ReportLabel drawer;
  final int openingMinor;
  final int expectedMinor;
  final int? countedMinor;
  final int? differenceMinor;

  /// When it was closed (ISO 8601); null while open.
  final String? closedAt;

  /// Money rows that reached the server after the closing.
  final int lateCount;

  bool get closed => closedAt != null;

  @override
  List<Object?> get props => <Object?>[
    id,
    day,
    branchId,
    drawer,
    openingMinor,
    expectedMinor,
    countedMinor,
    differenceMinor,
    closedAt,
    lateCount,
  ];
}

/// What a patient still owes on one invoice.
class DebtFact extends Equatable {
  const DebtFact({
    required this.contactId,
    required this.patient,
    required this.invoiceId,
    required this.issuedDay,
    required this.owedMinor,
    this.phone,
  });

  final String contactId;
  final ReportLabel patient;
  final String? phone;
  final String invoiceId;
  final String issuedDay;
  final int owedMinor;

  @override
  List<Object?> get props => <Object?>[contactId, patient, phone, invoiceId, issuedDay, owedMinor];
}

/// One visit, with the patient's first visit ever and how they heard of the clinic.
class VisitFact extends Equatable {
  const VisitFact({
    required this.contactId,
    required this.day,
    required this.firstDay,
    this.branchId,
    this.doctorId,
    this.source,
  });

  final String contactId;
  final String day;

  /// The day of the patient's first visit (at any branch).
  final String firstDay;
  final String? branchId;
  final String? doctorId;

  /// `walk_in`, `referral`, `ad`, `website`, `other`, `import`.
  final String? source;

  bool get isNew => firstDay == day;

  @override
  List<Object?> get props => <Object?>[contactId, day, firstDay, branchId, doctorId, source];
}

/// One appointment.
class ApptFact extends Equatable {
  const ApptFact({
    required this.day,
    required this.status,
    this.starts,
    this.doctorId,
    this.branchId,
  });

  final String day;

  /// `booked`, `confirmed`, `arrived`, `in_room`, `done`, `no_show`, `cancelled`.
  final String status;

  /// `HH:MM`; null for a walk-in without a time.
  final String? starts;
  final String? doctorId;
  final String? branchId;

  bool get attended => status == 'arrived' || status == 'in_room' || status == 'done';

  @override
  List<Object?> get props => <Object?>[day, status, starts, doctorId, branchId];
}

/// One line of the activity log (`audit_log`).
class AuditFact extends Equatable {
  const AuditFact({
    required this.at,
    required this.entity,
    required this.action,
    this.memberId,
    this.reason,
  });

  /// ISO 8601.
  final String at;
  final String entity;
  final String action;
  final String? memberId;
  final String? reason;

  @override
  List<Object?> get props => <Object?>[at, entity, action, memberId, reason];
}

/// The newest activity rows and whether there were more.
class AuditPage extends Equatable {
  const AuditPage({required this.rows, this.more = false, this.names = const ReportNames()});

  final List<AuditFact> rows;
  final bool more;
  final ReportNames names;

  @override
  List<Object?> get props => <Object?>[rows, more, names];
}

/// One invoice line issued in the period (invoices not voided), for the services report.
class ServiceLineFact extends Equatable {
  const ServiceLineFact({
    required this.qty,
    required this.totalMinor,
    this.itemId,
    this.categoryId,
    this.doctorId,
  });

  final int qty;
  final int totalMinor;
  final String? itemId;
  final String? categoryId;
  final String? doctorId;

  @override
  List<Object?> get props => <Object?>[qty, totalMinor, itemId, categoryId, doctorId];
}

/// The choices of the filter bar.
class ReportOptions extends Equatable {
  const ReportOptions({
    this.clinicName = '',
    this.branches = const <ReportChoice>[],
    this.doctors = const <ReportChoice>[],
    this.members = const <ReportChoice>[],
    this.actions = const <String>[],
  });

  /// Printed at the top of a report.
  final String clinicName;
  final List<ReportChoice> branches;
  final List<ReportChoice> doctors;
  final List<ReportChoice> members;

  /// The actions found in the activity log (`create`, `update`, `void`…).
  final List<String> actions;

  @override
  List<Object?> get props => <Object?>[clinicName, branches, doctors, members, actions];
}

class ReportChoice extends Equatable {
  const ReportChoice(this.id, this.label);

  final String id;
  final ReportLabel label;

  @override
  List<Object?> get props => <Object?>[id, label];
}
