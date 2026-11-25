import 'package:equatable/equatable.dart';

/// The report group of a flow (FR-024); reminders and care never count in "Synapse earned you".
enum ReportGroup {
  newLeads('new_leads'),
  bringBack('bring_back'),
  nextTreatment('next_treatment'),
  care('care');

  const ReportGroup(this.code);

  final String code;

  static ReportGroup fromCode(Object? code) => switch (code) {
    'new_leads' => newLeads,
    'bring_back' => bringBack,
    'next_treatment' => nextTreatment,
    _ => care,
  };
}

/// Message warnings (research R15).
enum MessageWarning {
  manyStop('many_stop'),
  readNoReply('read_not_answered');

  const MessageWarning(this.code);

  final String code;
}

/// One flow's figures for a period, or a group's totals (research R14, FR-025). [entered] counts the real runs that
/// entered in the period; the message figures sum the flow's step statistics of the period's days; booked and
/// arrived after count those runs whose person booked / came within the flow window after entering; [paidAfterMinor]
/// is 017's "after the flow". [costUsdMicro] and [costMinor] are null for a member without reports.money_ads;
/// [costMinor] is also null when a month with a cost has no rate.
class FlowReportRow extends Equatable {
  const FlowReportRow({
    required this.flowId,
    required this.name,
    required this.group,
    this.nameAr = '',
    this.key = '',
    this.paused = false,
    this.entered = 0,
    this.sent = 0,
    this.delivered = 0,
    this.read = 0,
    this.replied = 0,
    this.stopped = 0,
    this.bookedAfter = 0,
    this.arrivedAfter = 0,
    this.paidAfterMinor = 0,
    this.costUsdMicro,
    this.costMinor,
    this.warnings = const <MessageWarning>{},
  });

  final String flowId;
  final String name;
  final String nameAr;
  final String key;
  final bool paused;
  final ReportGroup group;
  final int entered;
  final int sent;
  final int delivered;
  final int read;
  final int replied;
  final int stopped;
  final int bookedAfter;
  final int arrivedAfter;
  final int paidAfterMinor;
  final int? costUsdMicro;
  final int? costMinor;
  final Set<MessageWarning> warnings;

  String nameIn(String lang) => lang == 'ar' && nameAr.isNotEmpty ? nameAr : name;

  @override
  List<Object?> get props => <Object?>[
    flowId,
    name,
    nameAr,
    key,
    paused,
    group,
    entered,
    sent,
    delivered,
    read,
    replied,
    stopped,
    bookedAfter,
    arrivedAfter,
    paidAfterMinor,
    costUsdMicro,
    costMinor,
    warnings,
  ];
}

/// One message step of a flow for a period, with its rates' warnings (FR-027).
class MessageReportRow extends Equatable {
  const MessageReportRow({
    required this.flowId,
    required this.flowName,
    required this.stepId,
    this.flowNameAr = '',
    this.flowKey = '',
    this.stepKey,
    this.templateName,
    this.sent = 0,
    this.delivered = 0,
    this.read = 0,
    this.replied = 0,
    this.booked = 0,
    this.stopped = 0,
    this.warnings = const <MessageWarning>{},
  });

  final String flowId;
  final String flowName;
  final String flowNameAr;
  final String flowKey;
  final String stepId;
  final String? stepKey;
  final String? templateName;
  final int sent;
  final int delivered;
  final int read;
  final int replied;
  final int booked;
  final int stopped;
  final Set<MessageWarning> warnings;

  /// A rate over the messages sent in permille (0 when nothing was sent).
  int permille(int n) => sent == 0 ? 0 : n * 1000 ~/ sent;

  String flowNameIn(String lang) => lang == 'ar' && flowNameAr.isNotEmpty ? flowNameAr : flowName;

  @override
  List<Object?> get props => <Object?>[
    flowId,
    flowName,
    flowNameAr,
    flowKey,
    stepId,
    stepKey,
    templateName,
    sent,
    delivered,
    read,
    replied,
    booked,
    stopped,
    warnings,
  ];
}

/// "Synapse brought you back X patients this period (Y since the start), who paid Z" (FR-026). [sinceStart] is
/// null when the start is older than this PC holds; [amountMinor] only for reports.money_ads (the "brought back"
/// part of "Synapse earned you").
class BroughtBack extends Equatable {
  const BroughtBack({required this.people, this.sinceStart, this.amountMinor});

  final int people;
  final int? sinceStart;
  final int? amountMinor;

  @override
  List<Object?> get props => <Object?>[people, sinceStart, amountMinor];
}

/// The flows and messages page for a period (US4).
class FlowsReport extends Equatable {
  const FlowsReport({
    required this.flows,
    required this.groups,
    required this.messages,
    required this.broughtBack,
    this.minSent = 40,
    this.money = false,
    this.online = false,
  });

  /// Per flow, ordered by group then name.
  final List<FlowReportRow> flows;

  /// Totals per group (the sum of its flows), in the groups' order; groups with no flow are left out.
  final Map<ReportGroup, FlowReportRow> groups;

  final List<MessageReportRow> messages;
  final BroughtBack broughtBack;

  /// Warnings show from this many messages sent.
  final int minSent;

  final bool money;

  /// From the server (a period older than this PC holds).
  final bool online;

  bool get isEmpty => flows.isEmpty && messages.isEmpty;

  /// The same page with the brought-back amount (reports.money_ads; the card's "brought back" part).
  FlowsReport withBroughtBackAmount(int amountMinor) => FlowsReport(
    flows: flows,
    groups: groups,
    messages: messages,
    broughtBack: BroughtBack(
      people: broughtBack.people,
      sinceStart: broughtBack.sinceStart,
      amountMinor: amountMinor,
    ),
    minSent: minSent,
    money: true,
    online: online,
  );

  @override
  List<Object?> get props => <Object?>[
    flows,
    groups,
    messages,
    broughtBack,
    minSent,
    money,
    online,
  ];
}
