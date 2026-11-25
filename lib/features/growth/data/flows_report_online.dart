import 'package:synapse/features/growth/domain/entities/flow_report_row.dart';
import 'package:synapse/features/growth/domain/rules/flows_report_rules.dart';

/// The server's `growth_report` sections `flows` and `messages` (online, a period older than this PC holds) read
/// into the page's entities. Message cost stays in µUSD there; the converted cost is the card's (null here).
abstract final class FlowsReportOnline {
  static int _int(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

  static String _s(Object? v) => v is String ? v : '';

  static Set<MessageWarning> _warnings(Object? v) => <MessageWarning>{
    if (v is List)
      for (final Object? w in v)
        for (final MessageWarning m in MessageWarning.values)
          if (m.code == w) m,
  };

  static FlowsReport parse(Map<String, dynamic> j, {required bool money}) {
    final Map<String, dynamic> f = (j['flows'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final Map<String, dynamic> m = (j['messages'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final Map<String, dynamic> b =
        (f['brought_back'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final List<MessageReportRow> messages = <MessageReportRow>[
      for (final Object? e in (m['per_step'] as List<dynamic>?) ?? const <dynamic>[])
        if (e is Map<String, dynamic>)
          MessageReportRow(
            flowId: _s(e['flow_id']),
            flowName: _s(e['name_en']),
            flowNameAr: _s(e['name_ar']),
            flowKey: _s(e['flow_key']),
            stepId: _s(e['step_id']),
            stepKey: e['step_key'] as String?,
            sent: _int(e['sent']),
            delivered: _int(e['delivered']),
            read: _int(e['read']),
            replied: _int(e['replied']),
            booked: _int(e['booked']),
            stopped: _int(e['stopped']),
            warnings: _warnings(e['warnings']),
          ),
    ];
    final List<FlowReportRow> rows = <FlowReportRow>[
      for (final Object? e in (f['per_flow'] as List<dynamic>?) ?? const <dynamic>[])
        if (e is Map<String, dynamic>)
          FlowReportRow(
            flowId: _s(e['flow_id']),
            key: _s(e['key']),
            name: _s(e['name_en']),
            nameAr: _s(e['name_ar']),
            group: ReportGroup.fromCode(e['group']),
            paused: e['state'] == 'paused',
            entered: _int(e['runs_entered']),
            sent: _int(e['sent']),
            delivered: _int(e['delivered']),
            read: _int(e['read']),
            replied: _int(e['replied']),
            stopped: _int(e['stopped']),
            bookedAfter: _int(e['booked_after']),
            arrivedAfter: _int(e['arrived_after']),
            paidAfterMinor: _int(e['paid_after_minor']),
            costUsdMicro: money && e['cost_usd_micro'] != null ? _int(e['cost_usd_micro']) : null,
            warnings: <MessageWarning>{
              for (final MessageReportRow x in messages)
                if (x.flowId == _s(e['flow_id'])) ...x.warnings,
            },
          ),
    ];
    final Map<String, dynamic> th =
        (m['thresholds'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    return FlowsReport(
      flows: rows,
      groups: FlowsReportRules.totals(rows, money: money),
      messages: messages,
      broughtBack: BroughtBack(
        people: _int(b['people']),
        sinceStart: b['people_since_start'] == null ? null : _int(b['people_since_start']),
        amountMinor: money && b['amount_minor'] != null ? _int(b['amount_minor']) : null,
      ),
      minSent: th['min_sent'] == null ? 40 : _int(th['min_sent']),
      money: money,
      online: true,
    );
  }
}
