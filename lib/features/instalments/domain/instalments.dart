import 'package:equatable/equatable.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning_mode.dart';

/// One row of an instalment agreement (specs/032 §D). [seq] 0 is the down payment.
class Instalment extends Equatable {
  const Instalment({required this.seq, required this.dueOn, required this.amountMinor});

  final int seq;

  /// A calendar day (no time).
  final DateTime dueOn;
  final int amountMinor;

  bool get isDown => seq == 0;

  Instalment copyWith({DateTime? dueOn, int? amountMinor}) => Instalment(
    seq: seq,
    dueOn: dueOn ?? this.dueOn,
    amountMinor: amountMinor ?? this.amountMinor,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'seq': seq,
    'due_on': InstalmentDates.iso(dueOn),
    'amount_minor': amountMinor,
  };

  static Instalment? fromJson(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final Object? seq = raw['seq'];
    final Object? amount = raw['amount_minor'];
    final DateTime? due = DateTime.tryParse('${raw['due_on'] ?? ''}');
    if (seq is! num || amount is! num || due == null) {
      return null;
    }
    return Instalment(
      seq: seq.toInt(),
      dueOn: DateTime.utc(due.year, due.month, due.day),
      amountMinor: amount.toInt(),
    );
  }

  @override
  List<Object?> get props => <Object?>[seq, dueOn, amountMinor];
}

abstract class InstalmentDates {
  static String iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static DateTime day(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  /// [months] calendar months after [d]; the 31st becomes the month's last day (Jan 31 + 1 = Feb 28/29).
  static DateTime addMonths(DateTime d, int months) {
    final int index = d.year * 12 + (d.month - 1) + months;
    final int year = index ~/ 12;
    final int month = index % 12 + 1;
    final int last = DateTime.utc(year, month + 1, 0).day;
    return DateTime.utc(year, month, d.day > last ? last : d.day);
  }
}

/// The equal split helper: a down payment, then [count] instalments every [stepMonths] months from [firstDue].
abstract class InstalmentSplit {
  /// Each instalment is the rest divided equally, rounded DOWN to [roundMinor] (e.g. 100 = whole pounds) so the
  /// patient sees round figures; the last one takes what is left, so the rows always add up to [totalMinor] to the
  /// piastre. Returns an empty list when the figures cannot make a plan (no total, a down payment above the
  /// total, no instalments while something is left).
  static List<Instalment> equal({
    required int totalMinor,
    required int downMinor,
    required int count,
    required DateTime firstDue,
    DateTime? downOn,
    int stepMonths = 1,
    int roundMinor = 1,
  }) {
    if (totalMinor <= 0 || downMinor < 0 || downMinor > totalMinor || count < 0 || count > 119) {
      return const <Instalment>[];
    }
    final int rest = totalMinor - downMinor;
    if (rest > 0 && count == 0) {
      return const <Instalment>[];
    }
    final List<Instalment> out = <Instalment>[];
    if (downMinor > 0) {
      out.add(
        Instalment(seq: 0, dueOn: InstalmentDates.day(downOn ?? firstDue), amountMinor: downMinor),
      );
    }
    if (rest == 0) {
      return out;
    }
    final int step = roundMinor < 1 ? 1 : roundMinor;
    int each = (rest ~/ count) ~/ step * step;
    if (each <= 0) {
      each = rest ~/ count;
    }
    if (each <= 0) {
      return const <Instalment>[];
    }
    final DateTime start = InstalmentDates.day(firstDue);
    for (int i = 0; i < count; i++) {
      final bool last = i == count - 1;
      out.add(
        Instalment(
          seq: i + 1,
          dueOn: InstalmentDates.addMonths(start, i * (stepMonths < 1 ? 1 : stepMonths)),
          amountMinor: last ? rest - each * (count - 1) : each,
        ),
      );
    }
    return out;
  }

  /// What the rows add up to.
  static int sum(Iterable<Instalment> rows) =>
      rows.fold<int>(0, (int a, Instalment r) => a + r.amountMinor);

  /// Why the rows cannot be saved for [totalMinor], or null when they can (the server checks the same).
  static InstalmentProblem? check(List<Instalment> rows, int totalMinor) {
    if (rows.isEmpty) {
      return InstalmentProblem.empty;
    }
    if (rows.any((Instalment r) => r.amountMinor <= 0)) {
      return InstalmentProblem.zeroRow;
    }
    final int s = sum(rows);
    if (s != totalMinor) {
      return s < totalMinor ? InstalmentProblem.short : InstalmentProblem.over;
    }
    return null;
  }
}

enum InstalmentProblem { empty, zeroRow, short, over }

/// An instalment's state, worked out from what was paid on the agreement; never stored.
enum InstalmentState { paid, partlyPaid, due, overdue, stopped }

class InstalmentLine extends Equatable {
  const InstalmentLine({
    required this.instalment,
    required this.paidMinor,
    required this.state,
    this.receiptNo,
    this.collectedOn,
  });

  final Instalment instalment;
  final int paidMinor;
  final InstalmentState state;

  /// The receipt and day of the collection made for this instalment (QA2 F53); null when it was paid by an
  /// ordinary payment on the invoice, or not at all.
  final String? receiptNo;
  final DateTime? collectedOn;

  int get leftMinor => instalment.amountMinor - paidMinor;

  bool get isOpen =>
      state == InstalmentState.due ||
      state == InstalmentState.partlyPaid ||
      state == InstalmentState.overdue;

  @override
  List<Object?> get props => <Object?>[instalment, paidMinor, state, receiptNo, collectedOn];
}

/// The same rule as the server's `payment_schedule_lines`: what is paid on the agreement goes to the instalments
/// oldest due first; past its day an instalment not fully paid is overdue.
abstract class InstalmentRules {
  static List<InstalmentLine> allocate({
    required List<Instalment> rows,
    required int paidMinor,
    required DateTime today,
    bool stopped = false,
  }) {
    final List<Instalment> sorted = List<Instalment>.of(rows)
      ..sort((Instalment a, Instalment b) {
        final int byDay = a.dueOn.compareTo(b.dueOn);
        return byDay != 0 ? byDay : a.seq.compareTo(b.seq);
      });
    final DateTime day = InstalmentDates.day(today);
    int left = paidMinor < 0 ? 0 : paidMinor;
    return <InstalmentLine>[
      for (final Instalment r in sorted)
        () {
          final int got = left >= r.amountMinor ? r.amountMinor : left;
          left -= got;
          final InstalmentState state = stopped
              ? InstalmentState.stopped
              : got >= r.amountMinor
              ? InstalmentState.paid
              : r.dueOn.isBefore(day)
              ? InstalmentState.overdue
              : got > 0
              ? InstalmentState.partlyPaid
              : InstalmentState.due;
          return InstalmentLine(instalment: r, paidMinor: got, state: state);
        }(),
    ];
  }
}

/// One agreement with its instalments worked out for today.
class InstalmentPlan extends Equatable {
  const InstalmentPlan({
    required this.id,
    required this.contactId,
    required this.totalMinor,
    required this.paidMinor,
    required this.lines,
    this.contactName,
    this.contactPhone,
    this.invoiceId,
    this.invoiceNumber,
    this.treatmentPlanId,
    this.planTitle,
    this.branchId,
    this.note,
    this.stopped = false,
  });

  final String id;
  final String contactId;
  final String? contactName;
  final String? contactPhone;
  final String? invoiceId;
  final String? invoiceNumber;
  final String? treatmentPlanId;
  final String? planTitle;
  final String? branchId;
  final String? note;
  final int totalMinor;

  /// Net paid on the agreement's invoices (capped by nothing: an overpayment shows as 0 left).
  final int paidMinor;
  final List<InstalmentLine> lines;

  /// Cancelled, or its invoice was voided.
  final bool stopped;

  List<Instalment> get rows => <Instalment>[for (final InstalmentLine l in lines) l.instalment];

  int get leftMinor {
    final int left = totalMinor - paidMinor;
    return left < 0 ? 0 : left;
  }

  /// What is past its day and not paid.
  int get overdueMinor => lines
      .where((InstalmentLine l) => l.state == InstalmentState.overdue)
      .fold<int>(0, (int a, InstalmentLine l) => a + l.leftMinor);

  /// The first instalment not fully paid.
  InstalmentLine? get next {
    for (final InstalmentLine l in lines) {
      if (l.isOpen) {
        return l;
      }
    }
    return null;
  }

  /// What falls due from today up to [until] (inclusive) and is not paid, overdue excluded.
  int dueBetween(DateTime today, DateTime until) => lines
      .where(
        (InstalmentLine l) =>
            (l.state == InstalmentState.due || l.state == InstalmentState.partlyPaid) &&
            !l.instalment.dueOn.isBefore(InstalmentDates.day(today)) &&
            !l.instalment.dueOn.isAfter(InstalmentDates.day(until)),
      )
      .fold<int>(0, (int a, InstalmentLine l) => a + l.leftMinor);

  /// What to collect now: the overdue amount, else the next instalment's balance.
  int get collectNowMinor {
    final int over = overdueMinor;
    if (over > 0) {
      return over;
    }
    return next?.leftMinor ?? 0;
  }

  @override
  List<Object?> get props => <Object?>[id, totalMinor, paidMinor, lines, stopped, invoiceId];
}

/// What the person card and the Desk show: the next instalment and what is overdue, over all live agreements.
class InstalmentDigest extends Equatable {
  const InstalmentDigest({required this.overdueMinor, this.nextAmountMinor, this.nextDueOn});

  final int overdueMinor;
  final int? nextAmountMinor;
  final DateTime? nextDueOn;

  bool get isEmpty => overdueMinor == 0 && nextAmountMinor == null;

  static InstalmentDigest of(Iterable<InstalmentPlan> plans) {
    int overdue = 0;
    InstalmentLine? next;
    for (final InstalmentPlan p in plans) {
      if (p.stopped) {
        continue;
      }
      overdue += p.overdueMinor;
      for (final InstalmentLine l in p.lines) {
        if ((l.state == InstalmentState.due || l.state == InstalmentState.partlyPaid) &&
            (next == null || l.instalment.dueOn.isBefore(next.instalment.dueOn))) {
          next = l;
        }
      }
    }
    return InstalmentDigest(
      overdueMinor: overdue,
      nextAmountMinor: next?.leftMinor,
      nextDueOn: next?.instalment.dueOn,
    );
  }

  @override
  List<Object?> get props => <Object?>[overdueMinor, nextAmountMinor, nextDueOn];
}

/// How the doctor earns on one agreement (specs/032 §E): every level that may set it, and the
/// doctor's name and share for the plain sentence.
class AgreementEarning extends Equatable {
  const AgreementEarning({
    this.agreement,
    this.plan,
    this.doctor,
    this.clinic,
    this.hasStepFee = false,
    this.doctorName = '',
    this.shareKind = 'none',
    this.shareValue = 0,
  });

  final EarningMode? agreement;
  final EarningMode? plan;
  final EarningMode? doctor;
  final EarningMode? clinic;
  final bool hasStepFee;
  final String doctorName;

  /// percent, amount or none; [shareValue] in basis points or minor units.
  final String shareKind;
  final int shareValue;

  /// The mode in force with [agreementMode] chosen on the agreement.
  EffectiveEarningMode inForce(EarningMode? agreementMode) => EarningModes.resolve(
    hasStepFee: hasStepFee,
    agreement: agreementMode,
    plan: plan,
    doctor: doctor,
    clinic: clinic,
  );

  /// What the agreement inherits when it sets nothing.
  EffectiveEarningMode get inherited => inForce(null);

  @override
  List<Object?> get props => <Object?>[
    agreement,
    plan,
    doctor,
    clinic,
    hasStepFee,
    doctorName,
    shareKind,
    shareValue,
  ];
}

/// One step's earning terms: the doctor who does it (null: the plan's) and his fixed fee.
class PlanStepTerms extends Equatable {
  const PlanStepTerms({required this.id, required this.name, this.doctorId, this.feeMinor});

  final String id;
  final String name;
  final String? doctorId;
  final int? feeMinor;

  PlanStepTerms copyWith({String? Function()? doctorId, int? Function()? feeMinor}) =>
      PlanStepTerms(
        id: id,
        name: name,
        doctorId: doctorId == null ? this.doctorId : doctorId(),
        feeMinor: feeMinor == null ? this.feeMinor : feeMinor(),
      );

  @override
  List<Object?> get props => <Object?>[id, name, doctorId, feeMinor];
}

/// A treatment plan's earning terms (specs/032 §E) and the clinic's doctors to choose from.
class PlanEarningTerms extends Equatable {
  const PlanEarningTerms({
    this.mode,
    this.caseFeeMinor,
    this.steps = const <PlanStepTerms>[],
    this.doctors = const <String, String>{},
  });

  final EarningMode? mode;
  final int? caseFeeMinor;
  final List<PlanStepTerms> steps;
  final Map<String, String> doctors;

  PlanEarningTerms copyWith({
    EarningMode? Function()? mode,
    int? Function()? caseFeeMinor,
    List<PlanStepTerms>? steps,
  }) => PlanEarningTerms(
    mode: mode == null ? this.mode : mode(),
    caseFeeMinor: caseFeeMinor == null ? this.caseFeeMinor : caseFeeMinor(),
    steps: steps ?? this.steps,
    doctors: doctors,
  );

  @override
  List<Object?> get props => <Object?>[mode, caseFeeMinor, steps, doctors];
}
