import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/theme/density.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_table.dart';
import 'package:synapse/features/growth/domain/entities/flow_report_row.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_format.dart';

/// The words of the report groups and message warnings.
abstract final class FlowsReportText {
  static String group(ReportGroup g) => switch (g) {
    ReportGroup.newLeads => GrowthStrings.groupNewLeads,
    ReportGroup.bringBack => GrowthStrings.groupBringBack,
    ReportGroup.nextTreatment => GrowthStrings.groupNextTreatment,
    ReportGroup.care => GrowthStrings.groupCare,
  }.tr();

  static String warning(MessageWarning w) => switch (w) {
    MessageWarning.manyStop => GrowthStrings.warnManyStop,
    MessageWarning.readNoReply => GrowthStrings.warnReadNoReply,
  }.tr();
}

/// A table's title with its explanation.
class FlowsTableTitle extends StatelessWidget {
  const FlowsTableTitle({required this.title, required this.help, super.key});

  final String title;
  final String help;

  @override
  Widget build(BuildContext context) => Row(
    spacing: AppSizes.s4,
    children: <Widget>[
      Text(title, style: context.type.title),
      AppInfoTip(title: title, body: help),
    ],
  );
}

/// The flows of the period by report group, each group followed by its totals (FR-025); a flow row opens 017's
/// flow screen. Message cost only when the report carries money (reports.money_ads).
class FlowsGroupsTable extends StatelessWidget {
  const FlowsGroupsTable({
    required this.report,
    required this.currency,
    required this.onOpenFlow,
    super.key,
  });

  final FlowsReport report;
  final String currency;
  final ValueChanged<String> onOpenFlow;

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    final AppTypography t = context.type;
    final List<FlowReportRow> items = <FlowReportRow>[
      for (final MapEntry<ReportGroup, FlowReportRow> g
          in report.groups.entries) ...<FlowReportRow>[
        ...report.flows.where((FlowReportRow f) => f.group == g.key),
        g.value,
      ],
    ];
    Widget n(FlowReportRow r, int v) => Text(
      GrowthFormat.count(v),
      style: r.flowId.isEmpty ? t.numeric(t.bodyStrong) : t.numeric(t.body),
    );
    return SizedBox(
      key: const ValueKey<String>('growth_flows_table'),
      height: 40 + AppDensity.rowHeight(context) * items.length + AppSizes.s8,
      child: AppTable<FlowReportRow>(
        columns: <AppTableColumn<FlowReportRow>>[
          AppTableColumn<FlowReportRow>(
            label: GrowthStrings.flowsFlow.tr(),
            flex: 4,
            cell: (_, FlowReportRow r) => r.flowId.isEmpty
                ? Text(
                    '${FlowsReportText.group(r.group)} · ${GrowthStrings.flowsTotal.tr()}',
                    style: t.bodyStrong,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  )
                : Row(
                    spacing: AppSizes.s8,
                    children: <Widget>[
                      Flexible(
                        child: Text(r.nameIn(lang), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                      if (r.paused) AppStatusChip(label: GrowthStrings.flowsPaused.tr()),
                      if (r.warnings.isNotEmpty)
                        AppStatusChip(
                          label: FlowsReportText.warning(r.warnings.first),
                          tone: AppTone.warning,
                          icon: AppIcons.warning,
                        ),
                    ],
                  ),
          ),
          AppTableColumn<FlowReportRow>(
            label: GrowthStrings.colEntered.tr(),
            endAligned: true,
            cell: (_, FlowReportRow r) => n(r, r.entered),
          ),
          AppTableColumn<FlowReportRow>(
            label: GrowthStrings.colSent.tr(),
            endAligned: true,
            cell: (_, FlowReportRow r) => n(r, r.sent),
          ),
          AppTableColumn<FlowReportRow>(
            label: GrowthStrings.colDelivered.tr(),
            endAligned: true,
            cell: (_, FlowReportRow r) => n(r, r.delivered),
          ),
          AppTableColumn<FlowReportRow>(
            label: GrowthStrings.colRead.tr(),
            endAligned: true,
            cell: (_, FlowReportRow r) => n(r, r.read),
          ),
          AppTableColumn<FlowReportRow>(
            label: GrowthStrings.colReplied.tr(),
            endAligned: true,
            cell: (_, FlowReportRow r) => n(r, r.replied),
          ),
          AppTableColumn<FlowReportRow>(
            label: GrowthStrings.colStopped.tr(),
            endAligned: true,
            cell: (_, FlowReportRow r) => n(r, r.stopped),
          ),
          AppTableColumn<FlowReportRow>(
            label: GrowthStrings.colBookedAfter.tr(),
            endAligned: true,
            cell: (_, FlowReportRow r) => n(r, r.bookedAfter),
          ),
          AppTableColumn<FlowReportRow>(
            label: GrowthStrings.colArrivedAfter.tr(),
            endAligned: true,
            cell: (_, FlowReportRow r) => n(r, r.arrivedAfter),
          ),
          AppTableColumn<FlowReportRow>(
            label: GrowthStrings.colPaidAfter.tr(),
            flex: 2,
            endAligned: true,
            cell: (_, FlowReportRow r) =>
                Text(GrowthFormat.money(r.paidAfterMinor, currency), style: t.numeric(t.body)),
          ),
          if (report.money)
            AppTableColumn<FlowReportRow>(
              label: GrowthStrings.colCost.tr(),
              flex: 2,
              endAligned: true,
              cell: (_, FlowReportRow r) =>
                  Text(GrowthFormat.moneyOrDash(r.costMinor, currency), style: t.numeric(t.body)),
            ),
        ],
        items: items,
        idOf: (FlowReportRow r) => r.flowId.isEmpty ? 'group:${r.group.code}' : r.flowId,
        onOpen: (FlowReportRow r) {
          if (r.flowId.isNotEmpty) {
            onOpenFlow(r.flowId);
          }
        },
      ),
    );
  }
}

/// Each message step with its rates over the messages sent and its warnings (FR-027); a row opens its flow.
class MessagesTable extends StatelessWidget {
  const MessagesTable({required this.messages, required this.onOpenFlow, super.key});

  final List<MessageReportRow> messages;
  final ValueChanged<String> onOpenFlow;

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    final AppTypography t = context.type;
    Widget rate(MessageReportRow m, int v) =>
        Text(GrowthFormat.permille(m.permille(v)), style: t.numeric(t.body));
    return SizedBox(
      key: const ValueKey<String>('growth_messages_table'),
      height: 40 + AppDensity.rowHeight(context) * messages.length + AppSizes.s8,
      child: AppTable<MessageReportRow>(
        columns: <AppTableColumn<MessageReportRow>>[
          AppTableColumn<MessageReportRow>(
            label: GrowthStrings.messagesMessage.tr(),
            flex: 4,
            cell: (_, MessageReportRow m) => Text(
              '${m.flowNameIn(lang)} · ${m.templateName ?? m.stepKey ?? AppFormat.emptyValue}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          AppTableColumn<MessageReportRow>(
            label: GrowthStrings.colSent.tr(),
            endAligned: true,
            cell: (_, MessageReportRow m) =>
                Text(GrowthFormat.count(m.sent), style: t.numeric(t.body)),
          ),
          AppTableColumn<MessageReportRow>(
            label: GrowthStrings.colDelivered.tr(),
            endAligned: true,
            cell: (_, MessageReportRow m) => rate(m, m.delivered),
          ),
          AppTableColumn<MessageReportRow>(
            label: GrowthStrings.colRead.tr(),
            endAligned: true,
            cell: (_, MessageReportRow m) => rate(m, m.read),
          ),
          AppTableColumn<MessageReportRow>(
            label: GrowthStrings.colReplied.tr(),
            endAligned: true,
            cell: (_, MessageReportRow m) => rate(m, m.replied),
          ),
          AppTableColumn<MessageReportRow>(
            label: GrowthStrings.messagesBooked.tr(),
            endAligned: true,
            cell: (_, MessageReportRow m) => rate(m, m.booked),
          ),
          AppTableColumn<MessageReportRow>(
            label: GrowthStrings.colStopped.tr(),
            endAligned: true,
            cell: (_, MessageReportRow m) => rate(m, m.stopped),
          ),
          AppTableColumn<MessageReportRow>(
            label: GrowthStrings.messagesTitle.tr(),
            flex: 3,
            cell: (_, MessageReportRow m) => Wrap(
              spacing: AppSizes.s4,
              children: <Widget>[
                for (final MessageWarning w in m.warnings)
                  AppStatusChip(
                    label: FlowsReportText.warning(w),
                    tone: AppTone.warning,
                    icon: AppIcons.warning,
                  ),
              ],
            ),
          ),
        ],
        items: messages,
        idOf: (MessageReportRow m) => '${m.flowId}:${m.stepId}',
        onOpen: (MessageReportRow m) => onOpenFlow(m.flowId),
      ),
    );
  }
}
