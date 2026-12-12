/// Keys for audit (`audit.*`).
abstract class AuditStrings {
  static const String auditTitle = 'audit.title';
  static const String auditEmpty = 'audit.empty';
  static const String auditLoading = 'audit.loading';
  static const String auditError = 'audit.error';
  static const String auditOfflineStale = 'audit.offline_stale';
  static const String auditFilterWho = 'audit.filter_who';
  static const String auditFilterWhat = 'audit.filter_what';
  static const String auditFilterRange = 'audit.filter_range';
  static const String auditFilterAll = 'audit.filter_all';
  static const String auditGroupRoles = 'audit.group_roles';
  static const String auditGroupApprovals = 'audit.group_approvals';
  static const String auditGroupMoney = 'audit.group_money';
  static const String auditGroupSecurity = 'audit.group_security';
  static const String auditSearch = 'audit.search';
  static const String auditRoleCreated = 'audit.role_created';
  static const String auditRoleSaved = 'audit.role_saved';
  static const String auditRoleCopied = 'audit.role_copied';
  static const String auditRoleDeleted = 'audit.role_deleted';
  static const String auditMemberRoleReassigned = 'audit.member_role_reassigned';
  static const String auditApprovalRequested = 'audit.approval_requested';
  static const String auditApprovalDecided = 'audit.approval_decided';
  static const String auditApprovalExpired = 'audit.approval_expired';
  static const String auditApprovalPinLocked = 'audit.approval_pin_locked';
  static const String auditApprovalPolicyChanged = 'audit.approval_policy_changed';
  static const String auditAdded = 'audit.added';
  static const String auditRemoved = 'audit.removed';
  static const String auditLimitsBefore = 'audit.limits_before';
  static const String auditLimitsAfter = 'audit.limits_after';
  static const String auditDetails = 'audit.details';
  static const String auditLoadMore = 'audit.load_more';
  static const String auditVisibilitySwitch = 'audit.visibility_switch';
  static const String auditQueueStepUndone = 'audit.queue_step_undone';
  static const String auditBranchAdded = 'audit.branch_added';
  static const String auditBranchChanged = 'audit.branch_changed';
  static const String auditBranchTurnedOff = 'audit.branch_turned_off';
  static const String auditPaymentDestinationChanged = 'audit.payment_destination_changed';
  static const String auditRangeToday = 'audit.range_today';
  static const String auditRange7 = 'audit.range_7';
  static const String auditRange30 = 'audit.range_30';
  static const String auditRangeMonth = 'audit.range_month';
  static const String auditRangeCustom = 'audit.range_custom';
  static const String auditShowing = 'audit.showing';
  static const String auditAllDates = 'audit.all_dates';
  static const String auditEmptyRange = 'audit.empty_range';
  static const String auditEmptyFiltered = 'audit.empty_filtered';
  static const String auditShowMonth = 'audit.show_month';
  static const String auditErrorDetail = 'audit.error_detail';
  static const String auditPickHelp = 'audit.pick_help';
  static const String auditRaw = 'audit.raw';

  // Plain words for the raw ids of the activity log (QA2 F45).
  static const Set<String> _knownActions = <String>{
    'appointment_cancelled',
    'appointment_rescheduled',
    'booking_policy.set',
    'cash_day_closed',
    'cash_day_opened',
    'item_changed',
    'consent_changed',
    'patient_merged',
    'department_changed',
    'device_registered',
    'doctor_day_status_set',
    'doctor_shift_changed',
    'doctor_changed',
    'growth_alert_hidden',
    'invoice_voided',
    'gender_changed',
    'member_created',
    'member_disabled',
    'member_enabled',
    'password_reset',
    'clinic_rules_changed',
    'money_settings_changed',
    'patient_rules_changed',
    'payer_catalogue_changed',
    'payment_refunded',
    'queue_arrival_undone',
    'queue_step_undone',
    'role_saved',
    'role_created',
    'role_copied',
    'role_deleted',
    'role_changed',
    'role_money_changed',
    'member_role_reassigned',
    'sync_change_discarded',
    'security_pin_wrong',
    'security_pin_blocked',
    'security_approver_pin_wrong',
    'security_approver_pin_locked',
    'security_clock_wrong',
    'approval_requested',
    'approval_decided',
    'approval_expired',
    'approval_pin_locked',
    'approval_policy_changed',
    'branch_added',
    'branch_changed',
    'branch_turned_off',
    'payment_destination_changed',
    'price_typed',
    'price_edited',
    'discount_given',
    'payment_method_changed',
    'review_accepted',
    'review_reversed',
    'void_duplicate',
    'visit_cancelled',
  };
  static const Set<String> _knownEntities = <String>{
    'appointments',
    'booking_policy_settings',
    'cash_day_closings',
    'cash_days',
    'catalog_items',
    'channel_consents',
    'contacts',
    'departments',
    'devices',
    'doctor_day_status',
    'doctors',
    'growth_alerts',
    'invoices',
    'members',
    'organizations',
    'payers',
    'payments',
    'queue_tickets',
    'roles',
    'sync_issues',
    'security_events',
    'visits',
    'branches',
    'approvals',
  };

  /// The translation key of an audit action id (`cash_day_closed`), or null for one with no words yet.
  static String? actionLabelKey(String action) =>
      _knownActions.contains(action) ? 'audit.label.action.${action.replaceAll('.', '_')}' : null;

  /// The translation key of an audited table (`invoices`), or null for one with no words yet.
  static String? entityLabelKey(String entity) =>
      _knownEntities.contains(entity) ? 'audit.label.entity.$entity' : null;
}
