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

  // Plain words for the raw ids of the activity log (QA2 F45 / F42).
  static const String labelActionAppointmentCancelled = 'audit.label.action.appointment_cancelled';
  static const String labelActionAppointmentRescheduled =
      'audit.label.action.appointment_rescheduled';
  static const String labelActionBookingPolicySet = 'audit.label.action.booking_policy_set';
  static const String labelActionCashDayClosed = 'audit.label.action.cash_day_closed';
  static const String labelActionCashDayOpened = 'audit.label.action.cash_day_opened';
  static const String labelActionItemChanged = 'audit.label.action.item_changed';
  static const String labelActionConsentChanged = 'audit.label.action.consent_changed';
  static const String labelActionPatientMerged = 'audit.label.action.patient_merged';
  static const String labelActionDepartmentChanged = 'audit.label.action.department_changed';
  static const String labelActionDeviceRegistered = 'audit.label.action.device_registered';
  static const String labelActionDoctorDayStatusSet = 'audit.label.action.doctor_day_status_set';
  static const String labelActionDoctorShiftChanged = 'audit.label.action.doctor_shift_changed';
  static const String labelActionDoctorChanged = 'audit.label.action.doctor_changed';
  static const String labelActionGrowthAlertHidden = 'audit.label.action.growth_alert_hidden';
  static const String labelActionInvoiceVoided = 'audit.label.action.invoice_voided';
  static const String labelActionGenderChanged = 'audit.label.action.gender_changed';
  static const String labelActionMemberCreated = 'audit.label.action.member_created';
  static const String labelActionMemberDisabled = 'audit.label.action.member_disabled';
  static const String labelActionMemberEnabled = 'audit.label.action.member_enabled';
  static const String labelActionPasswordReset = 'audit.label.action.password_reset';
  static const String labelActionClinicRulesChanged = 'audit.label.action.clinic_rules_changed';
  static const String labelActionMoneySettingsChanged = 'audit.label.action.money_settings_changed';
  static const String labelActionPatientRulesChanged = 'audit.label.action.patient_rules_changed';
  static const String labelActionPayerCatalogueChanged =
      'audit.label.action.payer_catalogue_changed';
  static const String labelActionPaymentRefunded = 'audit.label.action.payment_refunded';
  static const String labelActionQueueArrivalUndone = 'audit.label.action.queue_arrival_undone';
  static const String labelActionQueueStepUndone = 'audit.label.action.queue_step_undone';
  static const String labelActionRoleSaved = 'audit.label.action.role_saved';
  static const String labelActionRoleCreated = 'audit.label.action.role_created';
  static const String labelActionRoleCopied = 'audit.label.action.role_copied';
  static const String labelActionRoleDeleted = 'audit.label.action.role_deleted';
  static const String labelActionRoleChanged = 'audit.label.action.role_changed';
  static const String labelActionRoleMoneyChanged = 'audit.label.action.role_money_changed';
  static const String labelActionMemberRoleReassigned = 'audit.label.action.member_role_reassigned';
  static const String labelActionSyncChangeDiscarded = 'audit.label.action.sync_change_discarded';
  static const String labelActionApprovalRequested = 'audit.label.action.approval_requested';
  static const String labelActionApprovalDecided = 'audit.label.action.approval_decided';
  static const String labelActionApprovalExpired = 'audit.label.action.approval_expired';
  static const String labelActionApprovalPinLocked = 'audit.label.action.approval_pin_locked';
  static const String labelActionApprovalPolicyChanged =
      'audit.label.action.approval_policy_changed';
  static const String labelActionBranchAdded = 'audit.label.action.branch_added';
  static const String labelActionBranchChanged = 'audit.label.action.branch_changed';
  static const String labelActionBranchTurnedOff = 'audit.label.action.branch_turned_off';
  static const String labelActionPaymentDestinationChanged =
      'audit.label.action.payment_destination_changed';
  static const String labelActionPriceTyped = 'audit.label.action.price_typed';
  static const String labelActionPriceEdited = 'audit.label.action.price_edited';
  static const String labelActionDiscountGiven = 'audit.label.action.discount_given';
  static const String labelActionPaymentMethodChanged = 'audit.label.action.payment_method_changed';
  static const String labelActionReviewAccepted = 'audit.label.action.review_accepted';
  static const String labelActionReviewReversed = 'audit.label.action.review_reversed';
  static const String labelActionVoidDuplicate = 'audit.label.action.void_duplicate';
  static const String labelActionVisitCancelled = 'audit.label.action.visit_cancelled';
  static const String labelActionSecurityPinWrong = 'audit.label.action.security_pin_wrong';
  static const String labelActionSecurityPinBlocked = 'audit.label.action.security_pin_blocked';
  static const String labelActionSecurityApproverPinWrong =
      'audit.label.action.security_approver_pin_wrong';
  static const String labelActionSecurityApproverPinLocked =
      'audit.label.action.security_approver_pin_locked';
  static const String labelActionSecurityClockWrong = 'audit.label.action.security_clock_wrong';
  static const String labelEntityAppointments = 'audit.label.entity.appointments';
  static const String labelEntityBookingPolicySettings =
      'audit.label.entity.booking_policy_settings';
  static const String labelEntityCashDayClosings = 'audit.label.entity.cash_day_closings';
  static const String labelEntityCashDays = 'audit.label.entity.cash_days';
  static const String labelEntityCatalogItems = 'audit.label.entity.catalog_items';
  static const String labelEntityChannelConsents = 'audit.label.entity.channel_consents';
  static const String labelEntityContacts = 'audit.label.entity.contacts';
  static const String labelEntityDepartments = 'audit.label.entity.departments';
  static const String labelEntityDevices = 'audit.label.entity.devices';
  static const String labelEntityDoctorDayStatus = 'audit.label.entity.doctor_day_status';
  static const String labelEntityDoctors = 'audit.label.entity.doctors';
  static const String labelEntityGrowthAlerts = 'audit.label.entity.growth_alerts';
  static const String labelEntityInvoices = 'audit.label.entity.invoices';
  static const String labelEntityMembers = 'audit.label.entity.members';
  static const String labelEntityOrganizations = 'audit.label.entity.organizations';
  static const String labelEntityPayers = 'audit.label.entity.payers';
  static const String labelEntityPayments = 'audit.label.entity.payments';
  static const String labelEntityQueueTickets = 'audit.label.entity.queue_tickets';
  static const String labelEntityRoles = 'audit.label.entity.roles';
  static const String labelEntitySyncIssues = 'audit.label.entity.sync_issues';
  static const String labelEntityVisits = 'audit.label.entity.visits';
  static const String labelEntityBranches = 'audit.label.entity.branches';
  static const String labelEntityApprovals = 'audit.label.entity.approvals';
  static const String labelEntitySecurityEvents = 'audit.label.entity.security_events';

  static const Map<String, String> _actionKeys = <String, String>{
    'appointment_cancelled': labelActionAppointmentCancelled,
    'appointment_rescheduled': labelActionAppointmentRescheduled,
    'booking_policy.set': labelActionBookingPolicySet,
    'cash_day_closed': labelActionCashDayClosed,
    'cash_day_opened': labelActionCashDayOpened,
    'item_changed': labelActionItemChanged,
    'consent_changed': labelActionConsentChanged,
    'patient_merged': labelActionPatientMerged,
    'department_changed': labelActionDepartmentChanged,
    'device_registered': labelActionDeviceRegistered,
    'doctor_day_status_set': labelActionDoctorDayStatusSet,
    'doctor_shift_changed': labelActionDoctorShiftChanged,
    'doctor_changed': labelActionDoctorChanged,
    'growth_alert_hidden': labelActionGrowthAlertHidden,
    'invoice_voided': labelActionInvoiceVoided,
    'gender_changed': labelActionGenderChanged,
    'member_created': labelActionMemberCreated,
    'member_disabled': labelActionMemberDisabled,
    'member_enabled': labelActionMemberEnabled,
    'password_reset': labelActionPasswordReset,
    'clinic_rules_changed': labelActionClinicRulesChanged,
    'money_settings_changed': labelActionMoneySettingsChanged,
    'patient_rules_changed': labelActionPatientRulesChanged,
    'payer_catalogue_changed': labelActionPayerCatalogueChanged,
    'payment_refunded': labelActionPaymentRefunded,
    'queue_arrival_undone': labelActionQueueArrivalUndone,
    'queue_step_undone': labelActionQueueStepUndone,
    'role_saved': labelActionRoleSaved,
    'role_created': labelActionRoleCreated,
    'role_copied': labelActionRoleCopied,
    'role_deleted': labelActionRoleDeleted,
    'role_changed': labelActionRoleChanged,
    'role_money_changed': labelActionRoleMoneyChanged,
    'member_role_reassigned': labelActionMemberRoleReassigned,
    'sync_change_discarded': labelActionSyncChangeDiscarded,
    'approval_requested': labelActionApprovalRequested,
    'approval_decided': labelActionApprovalDecided,
    'approval_expired': labelActionApprovalExpired,
    'approval_pin_locked': labelActionApprovalPinLocked,
    'approval_policy_changed': labelActionApprovalPolicyChanged,
    'branch_added': labelActionBranchAdded,
    'branch_changed': labelActionBranchChanged,
    'branch_turned_off': labelActionBranchTurnedOff,
    'payment_destination_changed': labelActionPaymentDestinationChanged,
    'price_typed': labelActionPriceTyped,
    'price_edited': labelActionPriceEdited,
    'discount_given': labelActionDiscountGiven,
    'payment_method_changed': labelActionPaymentMethodChanged,
    'review_accepted': labelActionReviewAccepted,
    'review_reversed': labelActionReviewReversed,
    'void_duplicate': labelActionVoidDuplicate,
    'visit_cancelled': labelActionVisitCancelled,
    'security_pin_wrong': labelActionSecurityPinWrong,
    'security_pin_blocked': labelActionSecurityPinBlocked,
    'security_approver_pin_wrong': labelActionSecurityApproverPinWrong,
    'security_approver_pin_locked': labelActionSecurityApproverPinLocked,
    'security_clock_wrong': labelActionSecurityClockWrong,
  };

  static const Map<String, String> _entityKeys = <String, String>{
    'appointments': labelEntityAppointments,
    'booking_policy_settings': labelEntityBookingPolicySettings,
    'cash_day_closings': labelEntityCashDayClosings,
    'cash_days': labelEntityCashDays,
    'catalog_items': labelEntityCatalogItems,
    'channel_consents': labelEntityChannelConsents,
    'contacts': labelEntityContacts,
    'departments': labelEntityDepartments,
    'devices': labelEntityDevices,
    'doctor_day_status': labelEntityDoctorDayStatus,
    'doctors': labelEntityDoctors,
    'growth_alerts': labelEntityGrowthAlerts,
    'invoices': labelEntityInvoices,
    'members': labelEntityMembers,
    'organizations': labelEntityOrganizations,
    'payers': labelEntityPayers,
    'payments': labelEntityPayments,
    'queue_tickets': labelEntityQueueTickets,
    'roles': labelEntityRoles,
    'sync_issues': labelEntitySyncIssues,
    'visits': labelEntityVisits,
    'branches': labelEntityBranches,
    'approvals': labelEntityApprovals,
    'security_events': labelEntitySecurityEvents,
  };

  /// The translation key of an audit action id (`cash_day_closed`), or null for one with no words yet.
  static String? actionLabelKey(String action) => _actionKeys[action];

  /// The translation key of an audited table (`invoices`), or null for one with no words yet.
  static String? entityLabelKey(String entity) => _entityKeys[entity];
}
