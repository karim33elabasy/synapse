import 'package:synapse/features/ad_cash/domain/rules/figures.dart';
import 'package:synapse/features/growth/domain/entities/flow_report_row.dart';
import 'package:synapse/features/growth/domain/rules/attribution.dart';

/// A flow as the page names it.
class FlowInfoFact {
  const FlowInfoFact({
    required this.id,
    required this.group,
    this.key = '',
    this.nameEn = '',
    this.nameAr = '',
    this.paused = false,
  });

  final String id;
  final String key;
  final String nameEn;
  final String nameAr;
  final ReportGroup group;
  final bool paused;
}

/// A message step's name.
class StepInfoFact {
  const StepInfoFact({required this.id, this.stepKey, this.templateName});

  final String id;
  final String? stepKey;
  final String? templateName;
}

/// One step's statistics of one month of the period's days (`flow_step_stats`).
class StepStatFact {
  const StepStatFact({
    required this.flowId,
    required this.stepId,
    required this.month,
    this.sent = 0,
    this.delivered = 0,
    this.read = 0,
    this.replied = 0,
    this.booked = 0,
    this.stopped = 0,
    this.paidMinor = 0,
    this.costUsdMicro = 0,
  });

  final String flowId;
  final String stepId;

  /// The first day of the month.
  final DateTime month;
  final int sent;
  final int delivered;
  final int read;
  final int replied;
  final int booked;
  final int stopped;
  final int paidMinor;
  final int costUsdMicro;
}

/// A run that entered in the period, with whether its person booked / came within the flow window after entering.
class RunReportFact {
  const RunReportFact({
    required this.flowId,
    this.phone,
    this.isTest = false,
    this.bookedAfter = false,
    this.arrivedAfter = false,
  });

  final String flowId;
  final String? phone;
  final bool isTest;
  final bool bookedAfter;
  final bool arrivedAfter;
}

/// The warning thresholds of R15 (the clinic's, decision 11).
class MessageThresholds {
  const MessageThresholds({
    this.minSent = 40,
    this.stopPct = 5,
    this.readPct = 60,
    this.replyPct = 5,
  });

  final int minSent;
  final int stopPct;
  final int readPct;
  final int replyPct;
}

/// The flows and messages page worked out on this PC (specs/019 R14, R15, FR-025 to FR-027), line by line the
/// server's `_growth_flows` and `_growth_messages`: a flow is shown when it has statistics or runs in the period;
/// runs of test mode and of test numbers never count; the group totals are the sums of their flows; message cost
/// (reports.money_ads) is converted per month with the USD rate as the card does (R9).
abstract final class FlowsReportRules {
  static String _digits(String s) => s.replaceAll(RegExp('[^0-9]'), '');

  static Set<MessageWarning> warnings(
    int sent,
    int read,
    int replied,
    int stopped,
    MessageThresholds t,
  ) => <MessageWarning>{
    if (sent >= t.minSent && stopped * 100 >= sent * t.stopPct) MessageWarning.manyStop,
    if (sent >= t.minSent && read * 100 >= sent * t.readPct && replied * 100 < sent * t.replyPct)
      MessageWarning.readNoReply,
  };

  static FlowsReport compute({
    required List<FlowInfoFact> flows,
    required List<StepInfoFact> steps,
    required List<StepStatFact> stats,
    required List<RunReportFact> runs,
    required BroughtBack broughtBack,
    required bool money,
    MessageThresholds thresholds = const MessageThresholds(),
    Set<String> testDigits = const <String>{},
    List<AdRateFact> rates = const <AdRateFact>[],
    String currency = 'EGP',
  }) {
    final Map<String, StepInfoFact> stepById = <String, StepInfoFact>{
      for (final StepInfoFact s in steps) s.id: s,
    };
    final Map<String, List<StepStatFact>> byFlow = <String, List<StepStatFact>>{};
    final Map<(String, String), List<StepStatFact>> byStep =
        <(String, String), List<StepStatFact>>{};
    for (final StepStatFact s in stats) {
      byFlow.putIfAbsent(s.flowId, () => <StepStatFact>[]).add(s);
      byStep.putIfAbsent((s.flowId, s.stepId), () => <StepStatFact>[]).add(s);
    }
    final Map<String, List<RunReportFact>> runsOf = <String, List<RunReportFact>>{};
    for (final RunReportFact r in runs) {
      final String? d = r.phone == null ? null : _digits(r.phone!);
      if (!r.isTest && (d == null || !testDigits.contains(d))) {
        runsOf.putIfAbsent(r.flowId, () => <RunReportFact>[]).add(r);
      }
    }
    int sum(List<StepStatFact> l, int Function(StepStatFact) f) =>
        l.fold(0, (int t, StepStatFact s) => t + f(s));

    final List<MessageReportRow> messages = <MessageReportRow>[];
    final Map<String, FlowInfoFact> infoOf = <String, FlowInfoFact>{
      for (final FlowInfoFact f in flows) f.id: f,
    };
    for (final MapEntry<(String, String), List<StepStatFact>> e in byStep.entries) {
      final FlowInfoFact? f = infoOf[e.key.$1];
      final List<StepStatFact> l = e.value;
      final int sent = sum(l, (StepStatFact s) => s.sent);
      final int read = sum(l, (StepStatFact s) => s.read);
      final int replied = sum(l, (StepStatFact s) => s.replied);
      final int stopped = sum(l, (StepStatFact s) => s.stopped);
      messages.add(
        MessageReportRow(
          flowId: e.key.$1,
          flowName: f?.nameEn ?? '',
          flowNameAr: f?.nameAr ?? '',
          flowKey: f?.key ?? '',
          stepId: e.key.$2,
          stepKey: stepById[e.key.$2]?.stepKey,
          templateName: stepById[e.key.$2]?.templateName,
          sent: sent,
          delivered: sum(l, (StepStatFact s) => s.delivered),
          read: read,
          replied: replied,
          booked: sum(l, (StepStatFact s) => s.booked),
          stopped: stopped,
          warnings: warnings(sent, read, replied, stopped, thresholds),
        ),
      );
    }
    messages.sort(
      (MessageReportRow a, MessageReportRow b) => a.flowName.compareTo(b.flowName) != 0
          ? a.flowName.compareTo(b.flowName)
          : (a.stepKey ?? '').compareTo(b.stepKey ?? '') != 0
          ? (a.stepKey ?? '').compareTo(b.stepKey ?? '')
          : a.stepId.compareTo(b.stepId),
    );

    final List<FlowReportRow> rows = <FlowReportRow>[];
    for (final FlowInfoFact f in flows) {
      final List<StepStatFact> l = byFlow[f.id] ?? const <StepStatFact>[];
      final List<RunReportFact> r = runsOf[f.id] ?? const <RunReportFact>[];
      if (l.isEmpty && r.isEmpty) {
        continue;
      }
      final Map<DateTime, int> usdByMonth = <DateTime, int>{};
      for (final StepStatFact s in l) {
        usdByMonth[s.month] = (usdByMonth[s.month] ?? 0) + s.costUsdMicro;
      }
      final int usd = sum(l, (StepStatFact s) => s.costUsdMicro);
      rows.add(
        FlowReportRow(
          flowId: f.id,
          key: f.key,
          name: f.nameEn,
          nameAr: f.nameAr,
          group: f.group,
          paused: f.paused,
          entered: r.length,
          sent: sum(l, (StepStatFact s) => s.sent),
          delivered: sum(l, (StepStatFact s) => s.delivered),
          read: sum(l, (StepStatFact s) => s.read),
          replied: sum(l, (StepStatFact s) => s.replied),
          stopped: sum(l, (StepStatFact s) => s.stopped),
          bookedAfter: r.where((RunReportFact x) => x.bookedAfter).length,
          arrivedAfter: r.where((RunReportFact x) => x.arrivedAfter).length,
          paidAfterMinor: sum(l, (StepStatFact s) => s.paidMinor),
          costUsdMicro: money ? usd : null,
          costMinor: money
              ? GrowthAttribution.messageCost(
                  <MessageCostFact>[
                    for (final MapEntry<DateTime, int> m in usdByMonth.entries)
                      MessageCostFact(month: m.key, usdMicro: m.value),
                  ],
                  rates,
                  currency,
                ).$1
              : null,
          warnings: <MessageWarning>{
            for (final MessageReportRow m in messages)
              if (m.flowId == f.id) ...m.warnings,
          },
        ),
      );
    }
    rows.sort(
      (FlowReportRow a, FlowReportRow b) => a.group.index != b.group.index
          ? a.group.index.compareTo(b.group.index)
          : a.name.compareTo(b.name),
    );
    return FlowsReport(
      flows: rows,
      groups: totals(rows, money: money),
      messages: messages,
      broughtBack: broughtBack,
      minSent: thresholds.minSent,
      money: money,
    );
  }

  /// The totals of each group: the sum of its flows (FR-025).
  static Map<ReportGroup, FlowReportRow> totals(List<FlowReportRow> rows, {required bool money}) {
    final Map<ReportGroup, FlowReportRow> out = <ReportGroup, FlowReportRow>{};
    for (final ReportGroup g in ReportGroup.values) {
      final List<FlowReportRow> l = rows.where((FlowReportRow r) => r.group == g).toList();
      if (l.isEmpty) {
        continue;
      }
      int s(int Function(FlowReportRow) f) => l.fold(0, (int t, FlowReportRow r) => t + f(r));
      final bool costKnown = l.every((FlowReportRow r) => r.costMinor != null);
      out[g] = FlowReportRow(
        flowId: '',
        name: g.code,
        group: g,
        entered: s((FlowReportRow r) => r.entered),
        sent: s((FlowReportRow r) => r.sent),
        delivered: s((FlowReportRow r) => r.delivered),
        read: s((FlowReportRow r) => r.read),
        replied: s((FlowReportRow r) => r.replied),
        stopped: s((FlowReportRow r) => r.stopped),
        bookedAfter: s((FlowReportRow r) => r.bookedAfter),
        arrivedAfter: s((FlowReportRow r) => r.arrivedAfter),
        paidAfterMinor: s((FlowReportRow r) => r.paidAfterMinor),
        costUsdMicro: money ? s((FlowReportRow r) => r.costUsdMicro ?? 0) : null,
        costMinor: money && costKnown ? s((FlowReportRow r) => r.costMinor ?? 0) : null,
      );
    }
    return out;
  }
}
