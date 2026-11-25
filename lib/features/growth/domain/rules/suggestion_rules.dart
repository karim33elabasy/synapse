import 'package:synapse/features/growth/domain/entities/flow_report_row.dart';
import 'package:synapse/features/growth/domain/entities/suggestion.dart';
import 'package:synapse/features/growth/domain/rules/flows_report_rules.dart';

/// A conversation's first question in the window and its first reply (null while unanswered), with its person's
/// phone (a test number never counts; null with no person yet).
class ReplyWaitFact {
  const ReplyWaitFact({
    required this.askedAt,
    required this.limitMinutes,
    this.repliedAt,
    this.phone,
  });

  final DateTime askedAt;
  final DateTime? repliedAt;
  final int limitMinutes;
  final String? phone;
}

/// A flow with the event keys of the rules that enter it (a rule's `enter_flow` action).
class SuggestionFlowFact {
  const SuggestionFlowFact({
    required this.id,
    required this.name,
    required this.state,
    required this.group,
    required this.updatedAt,
    this.enteredBy = const <String>{},
  });

  final String id;
  final String name;
  final String state;
  final String group;
  final DateTime updatedAt;
  final Set<String> enteredBy;
}

/// A person a call-task rule may name, with the phone (test numbers never count) and, for a plan, its list price.
class SuggestionPersonFact {
  const SuggestionPersonFact({required this.contactId, this.phone, this.priceMinor});

  final String contactId;
  final String? phone;
  final int? priceMinor;
}

/// A service or diagnosis of the last days: times recorded, patients with no next step, a switched-on rule.
class ServiceFact {
  const ServiceFact({
    required this.itemId,
    required this.recorded,
    required this.noNext,
    this.name,
  });

  final String itemId;
  final String? name;
  final int recorded;
  final int noNext;
}

/// A message step's statistics over the last 30 clinic days.
class StepFact {
  const StepFact({
    required this.stepId,
    required this.sent,
    required this.read,
    required this.replied,
    required this.stopped,
    this.flowId,
    this.label,
    this.stepKey,
  });

  final String stepId;
  final String? flowId;
  final String? label;
  final String? stepKey;
  final int sent;
  final int read;
  final int replied;
  final int stopped;
}

/// Everything the ten rules read, gathered from this PC's rows (`data/rules_sql.dart`).
class SuggestionFacts {
  const SuggestionFacts({
    this.replies = const <ReplyWaitFact>[],
    this.adLeadPhones = const <String?>[],
    this.flows = const <SuggestionFlowFact>[],
    this.due = 0,
    this.noShows = 0,
    this.ready = const <SuggestionPersonFact>[],
    this.recall = const <SuggestionPersonFact>[],
    this.plans = const <SuggestionPersonFact>[],
    this.services = const <ServiceFact>[],
    this.adSpend = const <String, int>{},
    this.adBookings = const <String, int>{},
    this.adNames = const <String, String>{},
    this.steps = const <StepFact>[],
    this.balances = const <String, int>{},
    this.arrivedPeople = 0,
    this.arrivedPaidMinor = 0,
    this.marks = const <SuggestionMark>[],
  });

  final List<ReplyWaitFact> replies;

  /// One entry (the phone) per lead from an ad in the race window.
  final List<String?> adLeadPhones;
  final List<SuggestionFlowFact> flows;

  /// Appointments due in the reminder window (cancellations left out) and their no-shows.
  final int due;
  final int noShows;
  final List<SuggestionPersonFact> ready;
  final List<SuggestionPersonFact> recall;
  final List<SuggestionPersonFact> plans;
  final List<ServiceFact> services;

  /// Per ad: its spend in the window (accounts in the clinic's currency) and the bookings of the people whose first
  /// touch is it.
  final Map<String, int> adSpend;
  final Map<String, int> adBookings;
  final Map<String, String> adNames;
  final List<StepFact> steps;

  /// Per person: the unpaid balance of invoices older than the debt window.
  final Map<String, int> balances;

  /// People with an arrival in the last 90 days and what they paid in those days (the "estimate" base).
  final int arrivedPeople;
  final int arrivedPaidMinor;
  final List<SuggestionMark> marks;
}

/// The ten suggestions on this PC (specs/019 R20, FR-034 to FR-039), line by line the server's
/// `_growth_suggestions` (M8): the same thresholds, counts, money at stake, order and marks. Computed, never stored.
abstract final class GrowthSuggestionRules {
  static int _n(Map<String, num> t, String k, int d) => (t[k] ?? d).toInt();

  static String _digits(String s) => s.replaceAll(RegExp('[^0-9]'), '');

  /// `round(a / b)` half away from zero, as Postgres rounds numerics.
  static int roundDiv(int a, int b) {
    final int sign = (a < 0) != (b < 0) ? -1 : 1;
    return sign * ((a.abs() * 2 + b.abs()) ~/ (b.abs() * 2));
  }

  /// The clinic's average paid per arriving patient over 90 days (FR-035), null without an arrival.
  static int? averagePaid(SuggestionFacts f) =>
      f.arrivedPeople == 0 ? null : roundDiv(f.arrivedPaidMinor, f.arrivedPeople);

  static bool _realPerson(SuggestionPersonFact p, Set<String> tests) {
    final String d = _digits(p.phone ?? '');
    return d.isEmpty || !tests.contains(d);
  }

  /// The suggestions that hold at [now], ordered by money at stake then rule order. [money]: reports.money_ads
  /// (`weak_ad` only then); without it no suggestion carries money and the order is the rule order alone (FR-003, as
  /// the server's review fix 20270120100000). [testDigits] the test numbers' digits.
  static List<Suggestion> evaluate(
    SuggestionFacts f, {
    required DateTime now,
    required Map<String, num> t,
    required bool money,
    Set<String> testDigits = const <String>{},
    bool includeMarked = false,
  }) {
    final int? avg = averagePaid(f);
    int? est(int people) => avg == null ? null : people * avg;
    final List<Suggestion> out = <Suggestion>[];

    // 1. Answer faster: the median wait for a first reply in the last 7 days is over the limit (test numbers left
    // out).
    final List<ReplyWaitFact> replies = <ReplyWaitFact>[
      for (final ReplyWaitFact r in f.replies)
        if (_realPerson(SuggestionPersonFact(contactId: '', phone: r.phone), testDigits)) r,
    ];
    if (replies.isNotEmpty) {
      final List<int> mins = <int>[];
      final List<int> over = <int>[];
      int late = 0;
      int lim = 0;
      for (final ReplyWaitFact r in replies) {
        final int m = (r.repliedAt ?? now).difference(r.askedAt).inSeconds ~/ 60;
        mins.add(m);
        over.add(m - r.limitMinutes);
        late += m > r.limitMinutes ? 1 : 0;
        lim = r.limitMinutes > lim ? r.limitMinutes : lim;
      }
      mins.sort();
      over.sort();
      final int mid = (over.length + 1) ~/ 2 - 1;
      if (over[mid] > 0) {
        out.add(
          Suggestion(
            rule: SuggestionRule.answerFaster,
            count: late,
            button: SuggestionButton.openList,
            moneyAtStakeMinor: est(late),
            estimate: true,
            numbers: <String, Object?>{
              'median_minutes': mins[mid],
              'limit_minutes': lim,
              'days': 7,
            },
          ),
        );
      }
    }

    // 2. Turn on the race; 3. turn on reminders.
    SuggestionFlowFact? paused(String group, String event) {
      final List<SuggestionFlowFact> c =
          <SuggestionFlowFact>[
            for (final SuggestionFlowFact x in f.flows)
              if (x.state == 'paused' && x.group == group && x.enteredBy.contains(event)) x,
          ]..sort((SuggestionFlowFact a, SuggestionFlowFact b) {
            final int u = b.updatedAt.compareTo(a.updatedAt);
            return u != 0 ? u : a.id.compareTo(b.id);
          });
      return c.isEmpty ? null : c.first;
    }

    bool on(String group, String event) => f.flows.any(
      (SuggestionFlowFact x) =>
          x.state == 'active' && x.group == group && x.enteredBy.contains(event),
    );

    final int leads = f.adLeadPhones
        .where(
          (String? p) => _realPerson(SuggestionPersonFact(contactId: '', phone: p), testDigits),
        )
        .length;
    if (leads >= _n(t, 'sugg_race_min_leads', 5) && !on('new_leads', 'lead_created')) {
      final SuggestionFlowFact? p = paused('new_leads', 'lead_created');
      out.add(
        Suggestion(
          rule: SuggestionRule.turnOnRace,
          count: leads,
          button: p == null ? SuggestionButton.askTeam : SuggestionButton.turnOnFlow,
          subjectKey: p?.id ?? '',
          subjectLabel: p?.name,
          moneyAtStakeMinor: est(leads),
          estimate: true,
          numbers: <String, Object?>{'leads': leads, 'days': _n(t, 'sugg_race_days', 14)},
        ),
      );
    }
    if (!on('care', 'appointment_booked') &&
        f.due > 0 &&
        f.noShows > 0 &&
        f.noShows * 100 >= f.due * _n(t, 'sugg_reminder_noshow_pct', 10)) {
      final SuggestionFlowFact? p = paused('care', 'appointment_booked');
      out.add(
        Suggestion(
          rule: SuggestionRule.turnOnReminders,
          count: f.noShows,
          button: p == null ? SuggestionButton.askTeam : SuggestionButton.turnOnFlow,
          subjectKey: p?.id ?? '',
          subjectLabel: p?.name,
          moneyAtStakeMinor: est(f.noShows),
          estimate: true,
          numbers: <String, Object?>{
            'no_shows': f.noShows,
            'due': f.due,
            'rate_pct': roundDiv(100 * f.noShows, f.due),
            'days': _n(t, 'sugg_reminder_days', 30),
          },
        ),
      );
    }

    // 4. Call the Ready leads; 5. recall not booked; 6. treatment not done.
    final List<String> ready = <String>[
      for (final SuggestionPersonFact p in f.ready)
        if (_realPerson(p, testDigits)) p.contactId,
    ];
    if (ready.isNotEmpty) {
      out.add(
        Suggestion(
          rule: SuggestionRule.callReady,
          count: ready.length,
          button: SuggestionButton.makeCallTasks,
          moneyAtStakeMinor: est(ready.length),
          estimate: true,
          contactIds: ready,
          numbers: <String, Object?>{'hours': _n(t, 'sugg_ready_hours', 48)},
        ),
      );
    }
    final List<String> recall = <String>[
      for (final SuggestionPersonFact p in f.recall)
        if (_realPerson(p, testDigits)) p.contactId,
    ];
    if (recall.length >= _n(t, 'sugg_recall_min', 5)) {
      out.add(
        Suggestion(
          rule: SuggestionRule.recallNotBooked,
          count: recall.length,
          button: SuggestionButton.makeCallTasks,
          moneyAtStakeMinor: est(recall.length),
          estimate: true,
          contactIds: recall,
          numbers: <String, Object?>{'days': _n(t, 'sugg_recall_days', 14)},
        ),
      );
    }
    final List<SuggestionPersonFact> plans = <SuggestionPersonFact>[
      for (final SuggestionPersonFact p in f.plans)
        if (_realPerson(p, testDigits)) p,
    ];
    final List<String> planPeople = <String>{
      for (final SuggestionPersonFact p in plans) p.contactId,
    }.toList();
    if (planPeople.isNotEmpty) {
      final int price = plans.fold<int>(
        0,
        (int s, SuggestionPersonFact p) => s + (p.priceMinor ?? 0),
      );
      out.add(
        Suggestion(
          rule: SuggestionRule.planNotDone,
          count: planPeople.length,
          button: SuggestionButton.makeCallTasks,
          moneyAtStakeMinor: price == 0 ? null : price,
          contactIds: planPeople,
          numbers: <String, Object?>{'days': _n(t, 'sugg_plan_days', 30)},
        ),
      );
    }

    // 7. Services with no next step: the one with most patients with no next step.
    final List<ServiceFact> services =
        <ServiceFact>[
          for (final ServiceFact s in f.services)
            if (s.recorded >= _n(t, 'sugg_service_min', 10) && s.noNext > 0) s,
        ]..sort((ServiceFact a, ServiceFact b) {
          final int c = b.noNext.compareTo(a.noNext);
          if (c != 0) return c;
          final int r = b.recorded.compareTo(a.recorded);
          return r != 0 ? r : a.itemId.compareTo(b.itemId);
        });
    if (services.isNotEmpty) {
      final ServiceFact s = services.first;
      out.add(
        Suggestion(
          rule: SuggestionRule.serviceNoNextStep,
          count: s.noNext,
          button: SuggestionButton.openNextSteps,
          subjectKey: s.itemId,
          subjectLabel: s.name,
          moneyAtStakeMinor: est(s.noNext),
          estimate: true,
          numbers: <String, Object?>{
            'recorded': s.recorded,
            'days': _n(t, 'sugg_service_days', 30),
          },
        ),
      );
    }

    // 8. Weak ad (reports.money_ads only).
    final Suggestion? weak = money ? _weakAd(f, t) : null;
    if (weak != null) {
      out.add(weak);
    }

    // 9. Change a message.
    final MessageThresholds mt = MessageThresholds(
      minSent: _n(t, 'msg_min_sent', 40),
      stopPct: _n(t, 'msg_stop_pct', 5),
      readPct: _n(t, 'msg_read_pct', 60),
      replyPct: _n(t, 'msg_reply_pct', 5),
    );
    final List<(StepFact, Set<MessageWarning>)> warned =
        <(StepFact, Set<MessageWarning>)>[
          for (final StepFact s in f.steps)
            if (FlowsReportRules.warnings(s.sent, s.read, s.replied, s.stopped, mt)
                case final Set<MessageWarning> w when w.isNotEmpty)
              (s, w),
        ]..sort(((StepFact, Set<MessageWarning>) a, (StepFact, Set<MessageWarning>) b) {
          final int c = b.$1.stopped.compareTo(a.$1.stopped);
          if (c != 0) return c;
          final int s = b.$1.sent.compareTo(a.$1.sent);
          return s != 0 ? s : a.$1.stepId.compareTo(b.$1.stepId);
        });
    if (warned.isNotEmpty) {
      final (StepFact s, Set<MessageWarning> w) = warned.first;
      out.add(
        Suggestion(
          rule: SuggestionRule.changeMessage,
          count: warned.length,
          button: SuggestionButton.openMessage,
          subjectKey: s.stepId,
          subjectLabel: s.label,
          numbers: <String, Object?>{
            'flow_id': s.flowId,
            'step_key': s.stepKey,
            'warnings': <String>[for (final MessageWarning x in w) x.code],
            'days': 30,
          },
        ),
      );
    }

    // 10. Old balances.
    final Map<String, int> owed = <String, int>{
      for (final MapEntry<String, int> e in f.balances.entries)
        if (e.value > 0) e.key: e.value,
    };
    if (owed.isNotEmpty) {
      out.add(
        Suggestion(
          rule: SuggestionRule.oldBalances,
          count: owed.length,
          button: SuggestionButton.openDebts,
          moneyAtStakeMinor: owed.values.fold<int>(0, (int s, int v) => s + v),
          numbers: <String, Object?>{'days': _n(t, 'sugg_debt_days', 30)},
        ),
      );
    }

    bool isMarked(Suggestion s) => f.marks.any(
      (SuggestionMark m) =>
          m.rule == s.rule.key &&
          (m.subjectKey.isEmpty || m.subjectKey == s.subjectKey) &&
          m.until.isAfter(now) &&
          !m.createdAt.isAfter(now),
    );
    final List<Suggestion> shown = <Suggestion>[
      for (final Suggestion s in out)
        if (includeMarked || !isMarked(s)) _withMark(s, isMarked(s), money: money),
    ]..sort(order);
    return shown;
  }

  /// Money at stake, highest first (none last), then the rule order (FR-035).
  static int order(Suggestion a, Suggestion b) {
    final int? ma = a.moneyAtStakeMinor;
    final int? mb = b.moneyAtStakeMinor;
    if (ma != mb) {
      if (ma == null) return 1;
      if (mb == null) return -1;
      return mb.compareTo(ma);
    }
    return a.rule.rank.compareTo(b.rule.rank);
  }

  /// [s] with its mark; without [money] its money at stake dropped (never shown, never ordering).
  static Suggestion _withMark(Suggestion s, bool marked, {required bool money}) =>
      marked == s.marked && (money || s.moneyAtStakeMinor == null)
      ? s
      : Suggestion(
          rule: s.rule,
          count: s.count,
          button: s.button,
          subjectKey: s.subjectKey,
          subjectLabel: s.subjectLabel,
          moneyAtStakeMinor: money ? s.moneyAtStakeMinor : null,
          estimate: s.estimate,
          contactIds: s.contactIds,
          numbers: s.numbers,
          marked: marked,
        );

  /// The weak ad: spent at least the account's cost per booking from ads and costs more than the multiple of it per
  /// booking (or has none); the one with most spend over its bookings' worth, with the best ad of the window. The
  /// bookings are those of the ads that spent in the window, as the spend is.
  static Suggestion? _weakAd(SuggestionFacts f, Map<String, num> t) {
    final int s = f.adSpend.values.fold<int>(0, (int a, int v) => a + v);
    final int b = f.adSpend.keys.fold<int>(0, (int a, String k) => a + (f.adBookings[k] ?? 0));
    if (s <= 0 || b <= 0) {
      return null;
    }
    final double mult = (t['sugg_weak_ad_multiple'] ?? 2).toDouble();
    String? id;
    int excess = 0;
    for (final MapEntry<String, int> e in f.adSpend.entries) {
      final int n = f.adBookings[e.key] ?? 0;
      final int spend = e.value;
      if (spend * b < s || (n > 0 && spend * b <= mult * s * n)) {
        continue;
      }
      final int x = roundDiv(spend * b - n * s, b);
      if (id == null || x > excess || (x == excess && e.key.compareTo(id) < 0)) {
        id = e.key;
        excess = x;
      }
    }
    if (id == null) {
      return null;
    }
    final int spend = f.adSpend[id]!;
    final int n = f.adBookings[id] ?? 0;
    String? best;
    for (final MapEntry<String, int> e in f.adSpend.entries) {
      final int bn = f.adBookings[e.key] ?? 0;
      if (bn == 0) {
        continue;
      }
      if (best == null) {
        best = e.key;
        continue;
      }
      final int cur = f.adBookings[best]!;
      final int cmp = (e.value * cur).compareTo(f.adSpend[best]! * bn);
      if (cmp < 0 || (cmp == 0 && (bn > cur || (bn == cur && e.key.compareTo(best) < 0)))) {
        best = e.key;
      }
    }
    final int days = _n(t, 'sugg_weak_ad_days', 14);
    return Suggestion(
      rule: SuggestionRule.weakAd,
      count: 1,
      button: SuggestionButton.openAd,
      subjectKey: id,
      subjectLabel: f.adNames[id] ?? id,
      moneyAtStakeMinor: excess,
      numbers: <String, Object?>{
        'spend_minor': spend,
        'bookings': n,
        'multiple': roundDiv(spend * b * 10, s * (n > 0 ? n : 1)) / 10,
        'cost_per_booking_minor': roundDiv(s, b),
        'days': days < 1 ? 1 : days,
        'best_ad_id': best,
        'best_label': best == null ? null : f.adNames[best],
      },
    );
  }
}
