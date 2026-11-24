import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/features/automation/domain/entities/flow.dart';
import 'package:synapse/features/automation/domain/params/flow_params.dart';

/// Who may do what with flows (decision 8) and the settings' limits (the checks of `flows` on the server).
abstract final class FlowRules {
  static const int defaultPriority = 5;
  static const int maxEntryCap = 5000;
  static const int maxReentryDays = 3650;

  /// A null member is the unlocked development app: everything is allowed.
  static bool canManage(CurrentMember? m) => m == null || m.can(Permission.automationManage);

  static bool canView(CurrentMember? m) => m == null || m.can(Permission.automationView);

  /// "Enter into a flow…": automation.manage, or reception's inbox.reply (the server's engine_enter).
  static bool canEnter(CurrentMember? m) =>
      m == null || m.can(Permission.automationManage) || m.can(Permission.inboxReply);

  /// "Stop for this person": automation.manage or patients.edit (the server's engine_stop_run).
  static bool canStop(CurrentMember? m) =>
      m == null || m.can(Permission.automationManage) || m.can(Permission.patientsEdit);

  /// A flow with people inside is not archived (the server refuses it too).
  static bool canArchive(FlowEntity f) => f.state != FlowState.archived && f.insideNow == 0;

  static ValidationFailure? validate(FlowSettingsParams p) {
    if (p.nameEn.trim().isEmpty && p.nameAr.trim().isEmpty) {
      return const ValidationFailure(field: 'name', messageKey: AutomationStrings.flowErrName);
    }
    if (p.nameEn.trim().length > 120 || p.nameAr.trim().length > 120) {
      return const ValidationFailure(field: 'name', messageKey: AutomationStrings.flowErrName);
    }
    if (p.priority < 1 || p.priority > 10) {
      return const ValidationFailure(
        field: 'priority',
        messageKey: AutomationStrings.flowErrPriority,
      );
    }
    if (p.dailyEntryCap < 1 || p.dailyEntryCap > maxEntryCap) {
      return const ValidationFailure(
        field: 'daily_entry_cap',
        messageKey: AutomationStrings.flowErrCap,
      );
    }
    if (p.reentry == FlowReentry.afterDays &&
        (p.reentryDays == null || p.reentryDays! < 1 || p.reentryDays! > maxReentryDays)) {
      return const ValidationFailure(
        field: 'reentry_days',
        messageKey: AutomationStrings.flowErrReentryDays,
      );
    }
    return null;
  }
}
