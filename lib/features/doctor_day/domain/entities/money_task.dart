import 'package:equatable/equatable.dart';
import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:uuid/uuid.dart';

/// The ids of every money row one money step writes, made from the step's own id (uuid v5), so
/// the same step run twice (on two PCs, or after a failure half-way) writes each row once: this PC
/// skips a row it already has, and the server keeps the first copy of an id.
class MoneyRowIds {
  const MoneyRowIds(this.key);

  /// The step's id (a [MoneyTask.id]); any uuid.
  final String key;

  static const Uuid _uuid = Uuid();

  String _of(String what) => _uuid.v5(key, what);

  /// The refund of one paid payment.
  String refundOf(String paymentId) => _of('refund|$paymentId');

  /// The credit a payment becomes when the money is kept as the patient's credit.
  String creditOf(String paymentId) => _of('credit|$paymentId');

  /// The void of one bill.
  String voidOf(String invoiceId) => _of('void|$invoiceId');

  /// The difference taken now (a deposit).
  String get deposit => _of('deposit');

  /// The difference given back from one credit row.
  String differenceOf(String creditId) => _of('difference|$creditId');

  /// Payment id → credit id, for every payment of [paid].
  Map<String, String> creditIds(PaidVisit paid) => <String, String>{
    for (final PaidPayment p in paid.payments) p.id: creditOf(p.id),
  };
}

/// One manager's approval a money step needs: a refund, a void or taking money (specs/007 T043).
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

  Map<String, Object?> toJson() => <String, Object?>{
    'kind': kind.value,
    'entity': entity,
    'entity_id': entityId,
    'amount_minor': amountMinor,
  };

  static MoneyAsk? fromJson(Object? j) {
    if (j is! Map) {
      return null;
    }
    final ApprovalKind? kind = ApprovalKind.of(j['kind'] as String?);
    final Object? entity = j['entity'];
    final Object? id = j['entity_id'];
    if (kind == null || entity is! String || id is! String) {
      return null;
    }
    final Object? amount = j['amount_minor'];
    return MoneyAsk(
      kind: kind,
      entity: entity,
      entityId: id,
      amountMinor: amount is num ? amount.toInt() : null,
    );
  }

  @override
  List<Object?> get props => <Object?>[kind, entity, entityId, amountMinor];
}

extension MoneyChoiceValue on MoneyChoice {
  String get value => switch (this) {
    MoneyChoice.refund => 'refund',
    MoneyChoice.keepCredit => 'keep_credit',
    MoneyChoice.collectDifference => 'collect_difference',
    MoneyChoice.refundDifference => 'refund_difference',
  };

  static MoneyChoice? of(String? v) {
    for (final MoneyChoice c in MoneyChoice.values) {
      if (c.value == v) {
        return c;
      }
    }
    return null;
  }
}

enum MoneyTaskStatus {
  waiting('waiting'),
  done('done'),
  dropped('dropped');

  const MoneyTaskStatus(this.value);
  final String value;

  static MoneyTaskStatus of(String? v) => MoneyTaskStatus.values.firstWhere(
    (MoneyTaskStatus s) => s.value == v,
    orElse: () => MoneyTaskStatus.waiting,
  );
}

/// Where the manager's answer stands for a waiting money step.
enum MoneyAnswer {
  /// Not all asked yet, or still pending.
  waiting,

  /// Every approval asked is approved: the step can be finished.
  approved,

  /// A manager said no (or a request ran out) and nothing is pending any more.
  refused,
}

/// The money of a moved or sent-home patient kept until a manager approves it (`money_tasks`),
/// finished from any PC ("Do now") or from the patient's money screen.
class MoneyTask extends Equatable {
  const MoneyTask({
    required this.id,
    required this.branchId,
    required this.appointmentId,
    required this.choice,
    required this.paid,
    required this.requestedBy,
    this.contactId,
    this.patientName,
    this.differenceMinor = 0,
    this.asks = const <MoneyAsk>[],
    this.reasonText = '',
    this.status = MoneyTaskStatus.waiting,
    this.approvals = const <String, String>{},
    this.answer = MoneyAnswer.waiting,
    this.createdAt,
  });

  final String id;
  final String branchId;
  final String appointmentId;
  final String? contactId;
  final String? patientName;
  final MoneyChoice choice;
  final int differenceMinor;

  /// What the patient had paid when reception chose (the rows the step writes from).
  final PaidVisit paid;
  final List<MoneyAsk> asks;
  final String reasonText;
  final String requestedBy;
  final MoneyTaskStatus status;
  final DateTime? createdAt;

  /// The approved requests of [requestedBy], by the row they cover (filled when read).
  final Map<String, String> approvals;
  final MoneyAnswer answer;

  MoneyRowIds get ids => MoneyRowIds(id);

  bool get isWaiting => status == MoneyTaskStatus.waiting;

  /// Approved and not finished: a "Do now" row.
  bool get isReady => isWaiting && answer == MoneyAnswer.approved;

  /// Which permissions finishing it needs when the member runs it without the approvals.
  Set<ApprovalKind> get kinds => <ApprovalKind>{for (final MoneyAsk a in asks) a.kind};

  /// The snapshot written to `money_tasks.plan`.
  Map<String, Object?> planJson() => <String, Object?>{
    'currency': paid.currency,
    'invoice_ids': paid.invoiceIds,
    'payments': <Map<String, Object?>>[
      for (final PaidPayment p in paid.payments)
        <String, Object?>{
          'id': p.id,
          'invoice_id': p.invoiceId,
          'amount_minor': p.amountMinor,
          'refunded_minor': p.refundedMinor,
          'method_id': p.methodId,
        },
    ],
    'asks': <Map<String, Object?>>[for (final MoneyAsk a in asks) a.toJson()],
  };

  /// Reads the plan back ([planJson]); missing parts are empty.
  static ({PaidVisit paid, List<MoneyAsk> asks}) readPlan(
    Map<String, dynamic> plan, {
    required String appointmentId,
    String? contactId,
  }) {
    final Object? pays = plan['payments'];
    final Object? invs = plan['invoice_ids'];
    final Object? asks = plan['asks'];
    int n(Object? v) => v is num ? v.toInt() : 0;
    return (
      paid: PaidVisit(
        appointmentId: appointmentId,
        currency: (plan['currency'] as String?) ?? '',
        contactId: contactId,
        invoiceIds: invs is List ? invs.whereType<String>().toList() : const <String>[],
        payments: <PaidPayment>[
          if (pays is List)
            for (final Object? p in pays)
              if (p is Map && p['id'] is String)
                PaidPayment(
                  id: p['id'] as String,
                  invoiceId: (p['invoice_id'] as String?) ?? '',
                  amountMinor: n(p['amount_minor']),
                  refundedMinor: n(p['refunded_minor']),
                  methodId: p['method_id'] as String?,
                ),
        ],
      ),
      asks: <MoneyAsk>[
        if (asks is List)
          for (final Object? a in asks) ?MoneyAsk.fromJson(a),
      ],
    );
  }

  @override
  List<Object?> get props => <Object?>[
    id,
    branchId,
    appointmentId,
    contactId,
    patientName,
    choice,
    differenceMinor,
    paid,
    asks,
    reasonText,
    requestedBy,
    status,
    approvals,
    answer,
    createdAt,
  ];
}
