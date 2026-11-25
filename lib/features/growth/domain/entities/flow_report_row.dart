import 'package:equatable/equatable.dart';

/// The report group of a flow (FR-024); reminders and care never count in "Synapse earned you".
enum ReportGroup { newLeads, bringBack, nextTreatment, care }

/// Message warnings (research R15).
enum MessageWarning { manyStop, readNoReply }

/// One flow's figures for a period (research R14, R15). [costUsdMicro] is null for a member without
/// reports.money_ads.
class FlowReportRow extends Equatable {
  const FlowReportRow({
    required this.flowId,
    required this.name,
    required this.group,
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
    this.warnings = const <MessageWarning>{},
  });

  final String flowId;
  final String name;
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
  final Set<MessageWarning> warnings;

  @override
  List<Object?> get props => <Object?>[
    flowId,
    name,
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
    warnings,
  ];
}
