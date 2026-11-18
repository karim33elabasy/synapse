import 'package:equatable/equatable.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';

/// How a clinic, a specialty or a doctor treats follow-ups (specs/visit-flow §3).
enum FollowUpMode {
  /// Within [FollowUpPolicy.days] of the last visit with the same doctor.
  auto('auto'),

  /// Only when the doctor granted one at checkout (until a date, free or paid).
  doctorDecides('doctor_decides'),

  /// Every visit is a new one.
  none('none');

  const FollowUpMode(this.value);
  final String value;

  static FollowUpMode? fromValue(Object? v) {
    for (final FollowUpMode m in FollowUpMode.values) {
      if (m.value == v) {
        return m;
      }
    }
    return null;
  }
}

/// What a follow-up costs. `paid` is the wire value of the reduced fee (kept from the first release).
enum FollowUpFee {
  /// Nothing: no invoice is made at arrival and checkout bills nothing for it.
  free('free'),

  /// A reduced fee: the price of the specialty's follow-up service (`service_type = follow_up`).
  paid('paid'),

  /// The full fee: the same as a new visit (the consultation service and its price).
  full('full');

  const FollowUpFee(this.value);
  final String value;

  static FollowUpFee? fromValue(Object? v) {
    for (final FollowUpFee f in FollowUpFee.values) {
      if (f.value == v) {
        return f;
      }
    }
    return null;
  }

  /// The follow-up is charged with the consultation (not the follow-up service).
  bool get usesConsultation => this == FollowUpFee.full;
}

/// One level's follow-up policy. The doctor's wins over the specialty's, which wins over the clinic's.
class FollowUpPolicy extends Equatable {
  const FollowUpPolicy({
    this.mode = FollowUpMode.auto,
    this.days = 14,
    this.fee = FollowUpFee.free,
    this.maxFree = 1,
  });

  /// Reads `{mode, days, fee, max_free}`; null when [m] sets no mode (that level inherits).
  static FollowUpPolicy? fromMap(Map<String, dynamic>? m, {int? fallbackDays}) {
    final FollowUpMode? mode = FollowUpMode.fromValue(m?['mode']);
    if (m == null || mode == null) {
      return null;
    }
    int? asInt(Object? v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);
    return FollowUpPolicy(
      mode: mode,
      days: (asInt(m['days']) ?? fallbackDays ?? 14).clamp(0, 365),
      fee: FollowUpFee.fromValue(m['fee']) ?? FollowUpFee.free,
      maxFree: m.containsKey('max_free') ? asInt(m['max_free']) : 1,
    );
  }

  /// The policy that applies: the first level that sets one, then the default.
  static FollowUpPolicy resolve({
    FollowUpPolicy? doctor,
    FollowUpPolicy? specialty,
    FollowUpPolicy? clinic,
  }) => doctor ?? specialty ?? clinic ?? const FollowUpPolicy();

  final FollowUpMode mode;
  final int days;
  final FollowUpFee fee;

  /// How many free follow-ups one visit gives; null = no limit.
  final int? maxFree;

  Map<String, Object?> toMap() => <String, Object?>{
    'mode': mode.value,
    'days': days,
    'fee': fee.value,
    'max_free': maxFree,
  };

  @override
  List<Object?> get props => <Object?>[mode, days, fee, maxFree];
}

/// The patient's last visit with a doctor that was not itself a follow-up (the visit follow-ups count from).
class LastVisit extends Equatable {
  const LastVisit({
    required this.date,
    this.visitId,
    this.grantUntil,
    this.grantFee,
    this.followUpsUsed = 0,
  });

  final DateTime date;

  /// Null when only the finished appointment is known (no visit was recorded).
  final String? visitId;

  /// The doctor's grant at checkout ("follow-up until …").
  final DateTime? grantUntil;
  final FollowUpFee? grantFee;

  /// Follow-ups already booked from this visit.
  final int followUpsUsed;

  @override
  List<Object?> get props => <Object?>[date, visitId, grantUntil, grantFee, followUpsUsed];
}

/// Why a type was suggested; the booking sheet turns it into one plain sentence.
enum AdviceReason {
  firstVisit,
  noFollowUps,
  withinFollowUp,
  followUpEnded,
  doctorGaveNone,
  freeUsedUp,
}

class VisitAdvice extends Equatable {
  const VisitAdvice({
    required this.kind,
    required this.reason,
    this.free = false,
    this.fee,
    this.last,
    this.until,
  });

  final AppointmentKind kind;
  final AdviceReason reason;

  /// A follow-up that costs nothing.
  final bool free;

  /// What the suggested follow-up costs; null for a new visit.
  final FollowUpFee? fee;
  final LastVisit? last;

  /// The last day of the follow-up period.
  final DateTime? until;

  @override
  List<Object?> get props => <Object?>[kind, reason, free, fee, last, until];
}

/// Suggests "new visit" or "follow-up" for a booking on [day] (specs/visit-flow §3). Reception has the last
/// word; this only suggests and explains.
abstract class VisitKindAdvisor {
  static DateTime _d(DateTime t) => DateTime(t.year, t.month, t.day);

  static VisitAdvice advise({
    required FollowUpPolicy policy,
    required LastVisit? last,
    required DateTime day,
  }) {
    if (last == null) {
      return const VisitAdvice(kind: AppointmentKind.newVisit, reason: AdviceReason.firstVisit);
    }
    if (policy.mode == FollowUpMode.none) {
      return VisitAdvice(
        kind: AppointmentKind.newVisit,
        reason: AdviceReason.noFollowUps,
        last: last,
      );
    }
    final DateTime until;
    final FollowUpFee fee;
    if (policy.mode == FollowUpMode.doctorDecides) {
      if (last.grantUntil == null) {
        return VisitAdvice(
          kind: AppointmentKind.newVisit,
          reason: AdviceReason.doctorGaveNone,
          last: last,
        );
      }
      until = _d(last.grantUntil!);
      fee = last.grantFee ?? policy.fee;
    } else {
      until = _d(last.date).add(Duration(days: policy.days));
      fee = policy.fee;
    }
    if (_d(day).isAfter(until)) {
      return VisitAdvice(
        kind: AppointmentKind.newVisit,
        reason: AdviceReason.followUpEnded,
        last: last,
        until: until,
      );
    }
    final bool usedUp =
        fee == FollowUpFee.free && policy.maxFree != null && last.followUpsUsed >= policy.maxFree!;
    return VisitAdvice(
      kind: AppointmentKind.followUp,
      reason: usedUp ? AdviceReason.freeUsedUp : AdviceReason.withinFollowUp,
      free: fee == FollowUpFee.free && !usedUp,
      // The free ones are used up: the next one costs the reduced fee.
      fee: usedUp ? FollowUpFee.paid : fee,
      last: last,
      until: until,
    );
  }
}

/// What checkout needs to ask the doctor's follow-up decision (specs/visit-flow §5 Phase 3).
class CheckoutFollowUp {
  const CheckoutFollowUp({
    required this.policy,
    this.departmentId,
    this.isFollowUpVisit = false,
    this.visitFee,
  });

  /// The policy in force for the doctor.
  final FollowUpPolicy policy;

  /// The doctor's specialty, to put its diagnoses first.
  final String? departmentId;

  /// This visit is itself a follow-up: it gives no new follow-up.
  final bool isFollowUpVisit;

  /// What this visit costs when it is a follow-up (the doctor's grant, else the rule, with the free ones
  /// counted); null for a new visit.
  final FollowUpFee? visitFee;

  /// A follow-up that costs nothing: checkout bills nothing for it.
  bool get isFreeFollowUp => isFollowUpVisit && visitFee == FollowUpFee.free;

  /// The follow-up block is shown: the visit can give one and the policy is not `none`.
  bool get asks => !isFollowUpVisit && policy.mode != FollowUpMode.none;
}
