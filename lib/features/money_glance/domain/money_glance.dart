import 'package:equatable/equatable.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/domain/rules/income_parts.dart';

/// Where a visit that was never invoiced stands.
enum NotInvoicedState {
  /// The patient left the room and no services were recorded.
  notRecorded,

  /// The services are recorded but no invoice was made for them.
  recordedNotBilled,
}

/// A visit (or a patient who left the room) with no invoice: money the clinic may never ask for.
class NotInvoicedVisit extends Equatable {
  const NotInvoicedVisit({
    required this.key,
    required this.day,
    required this.contactId,
    required this.patientName,
    required this.state,
    this.visitId,
    this.appointmentId,
    this.doctorId = '',
    this.branchId = '',
    this.phone,
    this.expectedMinor = 0,
  });

  /// The visit id, or the appointment id while nothing is recorded.
  final String key;
  final String day;
  final String contactId;
  final String patientName;
  final NotInvoicedState state;
  final String? visitId;
  final String? appointmentId;
  final String doctorId;
  final String branchId;
  final String? phone;

  /// The recorded services at their list prices (0 while nothing is recorded).
  final int expectedMinor;

  @override
  List<Object?> get props => <Object?>[
    key,
    day,
    contactId,
    patientName,
    state,
    visitId,
    appointmentId,
    doctorId,
    branchId,
    phone,
    expectedMinor,
  ];
}

/// A patient who owes the clinic: the total and the day of the oldest unpaid invoice.
class OwingPatient extends Equatable {
  const OwingPatient({
    required this.contactId,
    required this.patient,
    required this.owedMinor,
    required this.oldestDay,
    this.invoices = 1,
    this.phone,
  });

  final String contactId;
  final ReportLabel patient;
  final int owedMinor;
  final String oldestDay;
  final int invoices;
  final String? phone;

  @override
  List<Object?> get props => <Object?>[contactId, patient, owedMinor, oldestDay, invoices, phone];
}

/// A name and an amount (a doctor's or a service's collections).
class GlanceAmount extends Equatable {
  const GlanceAmount(this.id, this.label, this.amountMinor);

  final String id;
  final ReportLabel label;
  final int amountMinor;

  @override
  List<Object?> get props => <Object?>[id, label, amountMinor];
}

/// Open review flags: how many wait for a decision, and how many of them are held operations.
class ReviewCounts extends Equatable {
  const ReviewCounts({this.open = 0, this.held = 0});

  final int open;
  final int held;

  @override
  List<Object?> get props => <Object?>[open, held];
}

/// Non-cash money taken through a method that had no destination account (QA fix B, F12): it is in no account's
/// total until the owner chooses where the method pays.
class UnassignedCollections extends Equatable {
  const UnassignedCollections({this.count = 0, this.totalMinor = 0});

  final int count;
  final int totalMinor;

  @override
  List<Object?> get props => <Object?>[count, totalMinor];
}

/// The owner's 30-second money view of a period (accounts round 2): what came in, what was billed,
/// who owes, what was spent, what is left, what the clinic owes vendors, and the leaks with a way to
/// act on each. Every figure comes from the same rows (and rules) as the reports, so they agree.
class MoneyGlance extends Equatable {
  const MoneyGlance({
    required this.fromDay,
    required this.toDay,
    this.collectedMinor = 0,
    this.billedMinor = 0,
    this.outstandingMinor = 0,
    this.expensesMinor = 0,
    this.doctorsMinor = 0,
    this.vendorsOwedMinor = 0,
    this.owing = const <OwingPatient>[],
    this.byDoctor = const <GlanceAmount>[],
    this.byService = const <GlanceAmount>[],
    this.notInvoiced = const <NotInvoicedVisit>[],
    this.review = const ReviewCounts(),
    this.cashDifferences = const <CashDayFact>[],
    this.unassigned = const UnassignedCollections(),
  });

  /// Works the view out from the period's rows. [debts] are the unpaid invoices up to [toDay];
  /// [ledger] the doctors' pay rows (their share is a cost of the period, as in the daily summary).
  factory MoneyGlance.build({
    required String fromDay,
    required String toDay,
    required IncomeData income,
    required List<ServiceLineFact> lines,
    required List<ExpenseFact> expenses,
    required List<DebtFact> debts,
    required int doctorsMinor,
    required List<CashDayFact> cashDays,
    required List<NotInvoicedVisit> notInvoiced,
    required ReviewCounts review,
    required int vendorsOwedMinor,
    UnassignedCollections unassigned = const UnassignedCollections(),
  }) {
    final Map<String, OwingPatient> owing = <String, OwingPatient>{};
    for (final DebtFact d in debts) {
      if (d.owedMinor <= 0) {
        continue;
      }
      final OwingPatient? o = owing[d.contactId];
      owing[d.contactId] = OwingPatient(
        contactId: d.contactId,
        patient: d.patient,
        phone: d.phone,
        owedMinor: (o?.owedMinor ?? 0) + d.owedMinor,
        oldestDay: o == null || d.issuedDay.compareTo(o.oldestDay) < 0 ? d.issuedDay : o.oldestDay,
        invoices: (o?.invoices ?? 0) + 1,
      );
    }
    final List<OwingPatient> who = owing.values.toList()
      ..sort((OwingPatient a, OwingPatient b) {
        final int c = a.oldestDay.compareTo(b.oldestDay);
        return c != 0 ? c : b.owedMinor.compareTo(a.owedMinor);
      });
    final Map<String, int> doctor = <String, int>{};
    final Map<String, int> service = <String, int>{};
    for (final IncomePart p in IncomeParts.of(income)) {
      final String d = p.line?.doctorId ?? '';
      final String s = p.line?.itemId ?? '';
      doctor[d] = (doctor[d] ?? 0) + p.amountMinor;
      service[s] = (service[s] ?? 0) + p.amountMinor;
    }
    List<GlanceAmount> ranked(Map<String, int> m, Map<String, ReportLabel> names, String none) {
      final List<String> ids = m.keys.where((String k) => m[k] != 0).toList()
        ..sort((String a, String b) => m[b]!.compareTo(m[a]!));
      return <GlanceAmount>[
        for (final String id in ids) GlanceAmount(id, names[id] ?? ReportLabel.key(none), m[id]!),
      ];
    }

    return MoneyGlance(
      fromDay: fromDay,
      toDay: toDay,
      collectedMinor: IncomeParts.total(income.payments),
      billedMinor: lines.fold(0, (int a, ServiceLineFact l) => a + l.totalMinor),
      outstandingMinor: who.fold(0, (int a, OwingPatient o) => a + o.owedMinor),
      expensesMinor: expenses.fold(0, (int a, ExpenseFact e) => a + e.amountMinor),
      doctorsMinor: doctorsMinor,
      vendorsOwedMinor: vendorsOwedMinor,
      owing: who,
      byDoctor: ranked(doctor, income.names.doctors, noDoctorKey),
      byService: ranked(service, income.names.items, noServiceKey),
      notInvoiced: notInvoiced,
      review: review,
      cashDifferences: <CashDayFact>[
        for (final CashDayFact c in cashDays)
          if ((c.differenceMinor ?? 0) != 0) c,
      ]..sort((CashDayFact a, CashDayFact b) => b.day.compareTo(a.day)),
      unassigned: unassigned,
    );
  }

  /// The words for collections not tied to a doctor or a service (a deposit, an opening balance).
  static const String noDoctorKey = 'money_glance.no_doctor';
  static const String noServiceKey = 'money_glance.no_service';

  final String fromDay;
  final String toDay;

  /// Money in, refunds taken off (the same rows as the Income report).
  final int collectedMinor;

  /// Invoice lines issued in the period, voided invoices left out.
  final int billedMinor;

  /// What patients owe now on invoices up to the end of the period.
  final int outstandingMinor;
  final int expensesMinor;

  /// The doctors' share earned in the period.
  final int doctorsMinor;

  /// What the clinic owes labs and suppliers now (the whole clinic).
  final int vendorsOwedMinor;

  /// Who owes the clinic, oldest debt first.
  final List<OwingPatient> owing;
  final List<GlanceAmount> byDoctor;
  final List<GlanceAmount> byService;
  final List<NotInvoicedVisit> notInvoiced;
  final ReviewCounts review;

  /// Closed cash days whose count did not match, newest first.
  final List<CashDayFact> cashDifferences;

  /// Non-cash collections in the period that no account holds (their method has no destination).
  final UnassignedCollections unassigned;

  /// What is left: collected minus expenses minus the doctors' share.
  int get netMinor => collectedMinor - expensesMinor - doctorsMinor;

  /// The recorded value of the visits never invoiced.
  int get notInvoicedMinor =>
      notInvoiced.fold(0, (int a, NotInvoicedVisit v) => a + v.expectedMinor);

  /// The cash days' differences added up (negative: cash missing).
  int get cashDifferenceMinor =>
      cashDifferences.fold(0, (int a, CashDayFact c) => a + (c.differenceMinor ?? 0));

  /// How many leaks need someone's action.
  int get leakCount =>
      owing.length +
      notInvoiced.length +
      review.open +
      cashDifferences.length +
      (unassigned.count > 0 ? 1 : 0);

  @override
  List<Object?> get props => <Object?>[
    fromDay,
    toDay,
    collectedMinor,
    billedMinor,
    outstandingMinor,
    expensesMinor,
    doctorsMinor,
    vendorsOwedMinor,
    owing,
    byDoctor,
    byService,
    notInvoiced,
    review,
    cashDifferences,
    unassigned,
  ];
}
