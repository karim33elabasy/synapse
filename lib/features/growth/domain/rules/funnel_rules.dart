import 'package:equatable/equatable.dart';
import 'package:synapse/features/growth/domain/entities/funnel_result.dart';
import 'package:synapse/features/growth/domain/rules/dashboard_rules.dart';

/// One person of the funnel's cohort with what they reached (research R12), read from the PC's rows.
class FunnelFact extends Equatable {
  const FunnelFact({
    required this.lead,
    this.talked = false,
    this.ready = false,
    this.bookedAt,
    this.arrived = false,
    this.paidNetMinor = 0,
    this.lostCode,
    this.lostAt,
    this.bookedAfterLost = false,
    this.stopped = false,
    this.cantReach = false,
    this.lastActivity,
    this.aiConcern = false,
  });

  final LeadFact lead;
  final bool talked;
  final bool ready;

  /// The first appointment made at or after the first touch.
  final DateTime? bookedAt;

  /// A ticket arrived at or after the first touch.
  final bool arrived;

  /// Payments, deposits and refunds after the first touch.
  final int paidNetMinor;

  /// The latest lost journey's reason key (`other_written` for one with only the old text), and when it was lost.
  final String? lostCode;
  final DateTime? lostAt;

  /// An appointment was made at or after the latest loss.
  final bool bookedAfterLost;

  /// Asked to stop, or not interested.
  final bool stopped;

  /// Unreachable, or no WhatsApp.
  final bool cantReach;

  /// The latest of the person's touches and inbound messages (UTC).
  final DateTime? lastActivity;
  final bool aiConcern;

  bool get booked => bookedAt != null;
  bool get paid => paidNetMinor > 0;

  @override
  List<Object?> get props => <Object?>[
    lead,
    talked,
    ready,
    bookedAt,
    arrived,
    paidNetMinor,
    lostCode,
    lostAt,
    bookedAfterLost,
    stopped,
    cantReach,
    lastActivity,
    aiConcern,
  ];
}

/// The funnel and the loss table (R12), the same as the server's `_growth_funnel`: a person counts at every step
/// they reached; skipped at a step = reached a later step without it; one loss reason per person who did not book
/// after its moment (a lost journey's reason, then stop, can't reach, went quiet); AI concerns counted apart.
abstract final class FunnelRules {
  static bool matches(LeadFact l, FunnelFilter f) =>
      (f.source == null || l.source == f.source) &&
      (f.campaignId == null || l.campaignId == f.campaignId);

  static FunnelResult compute(
    Iterable<FunnelFact> all,
    FunnelFilter filter, {
    required Set<String> testDigits,
    required DateTime today,
    required DateTime Function(DateTime utc) clinicDate,
    int quietDays = 30,
  }) {
    final List<FunnelFact> s = <FunnelFact>[
      for (final FunnelFact f in all)
        if (!DashboardRules.isTest(f.lead.phone, testDigits) && matches(f.lead, filter)) f,
    ];
    int n(bool Function(FunnelFact f) test) => s.where(test).length;
    final DateTime quietBefore = DateTime(today.year, today.month, today.day - quietDays);
    final Map<LossReason, List<String>> people = <LossReason, List<String>>{};
    void add(LossReason r, String id) => people.putIfAbsent(r, () => <String>[]).add(id);
    for (final FunnelFact f in s) {
      final LossReason? r = _reason(f, clinicDate, quietBefore);
      if (r != null) {
        add(r, f.lead.contactId);
      }
      if (!f.booked && f.aiConcern) {
        add(LossReason.aiConcern, f.lead.contactId);
      }
    }
    for (final List<String> ids in people.values) {
      ids.sort();
    }
    return FunnelResult(
      counts: <FunnelStep, int>{
        FunnelStep.lead: s.length,
        FunnelStep.talked: n((FunnelFact f) => f.talked),
        FunnelStep.ready: n((FunnelFact f) => f.ready),
        FunnelStep.booked: n((FunnelFact f) => f.booked),
        FunnelStep.arrived: n((FunnelFact f) => f.arrived),
        FunnelStep.paid: n((FunnelFact f) => f.paid),
      },
      skipped: <FunnelStep, int>{
        FunnelStep.lead: 0,
        FunnelStep.talked: n(
          (FunnelFact f) => !f.talked && (f.ready || f.booked || f.arrived || f.paid),
        ),
        FunnelStep.ready: n((FunnelFact f) => !f.ready && (f.booked || f.arrived || f.paid)),
        FunnelStep.booked: n((FunnelFact f) => !f.booked && (f.arrived || f.paid)),
        FunnelStep.arrived: n((FunnelFact f) => !f.arrived && f.paid),
        FunnelStep.paid: 0,
      },
      medianMinutesToBooking: DashboardRules.median(<int>[
        for (final FunnelFact f in s)
          if (f.booked) f.bookedAt!.difference(f.lead.at).inSeconds ~/ 60,
      ]),
      loss: <LossReason, int>{
        for (final MapEntry<LossReason, List<String>> e in people.entries) e.key: e.value.length,
      },
      lossPeople: people,
    );
  }

  static LossReason? _reason(
    FunnelFact f,
    DateTime Function(DateTime utc) clinicDate,
    DateTime quietBefore,
  ) {
    if (f.lostCode != null && !f.bookedAfterLost) {
      return LossReason.fromKey(f.lostCode) ?? LossReason.otherWritten;
    }
    if (f.booked) {
      return null;
    }
    if (f.stopped) {
      return LossReason.stop;
    }
    if (f.cantReach) {
      return LossReason.cantReach;
    }
    final DateTime last = f.lastActivity == null || f.lastActivity!.isBefore(f.lead.at)
        ? f.lead.at
        : f.lastActivity!;
    final DateTime d = clinicDate(last);
    return DateTime(d.year, d.month, d.day).isBefore(quietBefore) ? LossReason.wentQuiet : null;
  }
}
