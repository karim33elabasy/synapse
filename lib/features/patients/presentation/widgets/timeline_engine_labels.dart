import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/flow_labels.dart';

/// The timeline's lines of the engine (specs/017 T026): messages sent by flows, skipped, expired and failed sends
/// with their reason, and entries into and exits from flows. Null for any other type.
abstract final class TimelineEngineLabels {
  static const Set<String> types = <String>{
    'flow_message',
    'flow_skipped',
    'flow_entered',
    'flow_ended',
  };

  /// Skipped, expired and failed sends are muted lines.
  static bool muted(String type) => type == 'flow_skipped';

  /// The outcome of a call after messages (specs/016 US5).
  static String outcome(Object? v) => switch (v) {
    'booked' => InboxStrings.boardOutcomeBooked.tr(),
    'reached' => InboxStrings.boardOutcomeReached.tr(),
    'no_answer' => InboxStrings.boardOutcomeNoAnswer.tr(),
    'not_interested' => InboxStrings.boardOutcomeNotInterested.tr(),
    'wrong_number' => InboxStrings.boardOutcomeWrongNumber.tr(),
    _ => '${v ?? ''}',
  };

  static String? label(String type, Map<String, Object?> a, String lang) {
    if (!types.contains(type)) {
      return null;
    }
    final Object? ar = a['flow_ar'];
    final Object? en = a['flow'];
    final String flow =
        '${(lang == 'ar' && ar is String && ar.isNotEmpty) ? ar : (en ?? ar ?? '')}';
    final String reason = FlowLabels.reason(a['reason'] as String?);
    return switch (type) {
      'flow_message' => AutomationStrings.flowTlMessage.tr(args: <String>[flow]),
      'flow_skipped' =>
        (a['result'] == 'expire'
                ? AutomationStrings.flowTlExpired
                : (a['result'] == 'failed'
                      ? AutomationStrings.flowTlFailed
                      : AutomationStrings.flowTlSkipped))
            .tr(args: <String>[flow, reason]),
      'flow_entered' => AutomationStrings.flowTlEntered.tr(args: <String>[flow]),
      _ => AutomationStrings.flowTlEnded.tr(args: <String>[flow, reason]),
    };
  }
}
