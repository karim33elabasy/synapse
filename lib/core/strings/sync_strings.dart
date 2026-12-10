/// Keys for sync status and "Needs attention" (`sync.*`). One key per reason code is added in
/// the story that shows them.
abstract class SyncStrings {
  static const String upToDate = 'sync.status.up_to_date';
  static const String offline = 'sync.status.offline';
  static const String waiting = 'sync.status.waiting';
  static const String needsAttention = 'sync.status.needs_attention';
  static const String updating = 'sync.status.updating';
  static const String panelTitle = 'sync.panel.title';
  static const String panelUpToDate = 'sync.panel.up_to_date';
  static const String panelOffline = 'sync.panel.offline';
  static const String panelWaiting = 'sync.panel.waiting';
  static const String panelAttention = 'sync.panel.attention';
  static const String lastContact = 'sync.panel.last_contact';
  static const String neverContacted = 'sync.panel.never_contacted';
  static const String openAttention = 'sync.panel.open_attention';
  static const String close = 'sync.panel.close';

  // Needs attention
  static const String attentionTitle = 'sync.attention.title';
  static const String attentionIntro = 'sync.attention.intro';
  static const String attentionEmptyTitle = 'sync.attention.empty_title';
  static const String attentionEmptyBody = 'sync.attention.empty_body';
  static const String kindContactNew = 'sync.kind.contact_new';
  static const String kindContactChange = 'sync.kind.contact_change';
  static const String kindEvent = 'sync.kind.event';
  static const String kindAudit = 'sync.kind.audit';
  static const String kindOther = 'sync.kind.other';
  static const String reasonMemberSessionEnded = 'sync.reason.member_session_ended';
  static const String reasonMemberSessionMissing = 'sync.reason.member_session_missing';
  static const String reasonRefusedByServer = 'sync.reason.refused_by_server';
  static const String reasonCouldNotSend = 'sync.reason.could_not_send';
  static const String reasonNotAllowed = 'sync.reason.not_allowed';
  static const String reasonInvalidValue = 'sync.reason.invalid_value';
  static const String reasonUseRpc = 'sync.reason.use_rpc';
  static const String reasonBadTransition = 'sync.reason.bad_transition';
  static const String reasonApprovalNotAllowed = 'sync.reason.approval_not_allowed';
  static const String reasonApprovalMode = 'sync.reason.approval_mode';
  static const String sheetTitle = 'sync.sheet.title';
  static const String sheetWhat = 'sync.sheet.what';
  static const String sheetWho = 'sync.sheet.who';
  static const String sheetWhen = 'sync.sheet.when';
  static const String sheetWhy = 'sync.sheet.why';
  static const String sheetSomeone = 'sync.sheet.someone';
  static const String sheetNewPatientNote = 'sync.sheet.new_patient_note';
  static const String sheetOnlyOwner = 'sync.sheet.only_owner';
  static const String retry = 'sync.sheet.retry';
  static const String recordNotSaved = 'sync.record.not_saved';
  static const String recordNotSavedMany = 'sync.record.not_saved_many';
  static const String recordDetails = 'sync.record.details';
  static const String retried = 'sync.sheet.retried';
  static const String discard = 'sync.sheet.discard';
  static const String discarded = 'sync.sheet.discarded';
  static const String discardReasonLabel = 'sync.sheet.discard_reason_label';
  static const String discardReasonHelp = 'sync.sheet.discard_reason_help';
  static const String discardConfirm = 'sync.sheet.discard_confirm';
  static const String stillRefused = 'sync.errors.still_refused';
  static const String reasonRequired = 'sync.validation.reason_required';

  static String kindKey(String kind) => switch (kind) {
    'contact_new' => kindContactNew,
    'contact_change' => kindContactChange,
    'event' => kindEvent,
    'audit' => kindAudit,
    _ => kindOther,
  };

  /// One key per reason code (`SyncReasons`); anything unknown reads as "could not send".
  static String reasonKey(String reasonCode) => switch (reasonCode) {
    'member_session_ended' => reasonMemberSessionEnded,
    'member_session_missing' => reasonMemberSessionMissing,
    'refused_by_server' => reasonRefusedByServer,
    'not_allowed' => reasonNotAllowed,
    'invalid_value' => reasonInvalidValue,
    'use_rpc' => reasonUseRpc,
    'bad_transition' => reasonBadTransition,
    'approval_not_allowed' => reasonApprovalNotAllowed,
    'approval_mode' => reasonApprovalMode,
    'licence_ended' => reasonLicenceEnded,
    'contact_merged' => reasonContactMerged,
    'pregnancy_needs_female' => reasonPregnancyNeedsFemale,
    'merge_ticket_open' => reasonMergeTicketOpen,
    'not_your_room' => reasonNotYourRoom,
    'booking_forbidden' => reasonBookingForbidden,
    'overbook_forbidden' => reasonOverbookForbidden,
    'overbook_off' => reasonOverbookOff,
    'immutable_field' => reasonImmutableField,
    'stale_transition' => reasonStaleTransition,
    'walk_in_only' => reasonWalkInOnly,
    'doctor_day_closed' => reasonDoctorDayClosed,
    'doctor_day_full' => reasonDoctorDayFull,
    'doctor_leaves_early' => reasonDoctorLeavesEarly,
    'doctor_away' => reasonDoctorAway,
    'doctor_starts_late' => reasonDoctorStartsLate,
    'absence_refused' => reasonAbsenceRefused,
    'arrivals_stopped' => reasonArrivalsStopped,
    'branch_not_allowed' => reasonBranchNotAllowed,
    'assignee_not_in_branch' => reasonAssigneeNotInBranch,
    _ => reasonCouldNotSend,
  };
  static const String reasonNotYourRoom = 'sync.reason.not_your_room';
  static const String reasonBookingForbidden = 'sync.reason.booking_forbidden';
  static const String reasonOverbookForbidden = 'sync.reason.overbook_forbidden';
  static const String reasonOverbookOff = 'sync.reason.overbook_off';
  static const String reasonImmutableField = 'sync.reason.immutable_field';
  static const String reasonStaleTransition = 'sync.reason.stale_transition';
  static const String reasonLicenceEnded = 'sync.reason.licence_ended';
  static const String retryNeedsLicence = 'sync.sheet.retry_needs_licence';
  static const String reasonContactMerged = 'sync.reason.contact_merged';
  static const String reasonPregnancyNeedsFemale = 'sync.reason.pregnancy_needs_female';
  static const String reasonMergeTicketOpen = 'sync.reason.merge_ticket_open';
  static const String changeSetAsideToast = 'sync.toast.change_set_aside';
  static const String reasonWalkInOnly = 'sync.reason.walk_in_only';
  static const String reasonDoctorDayClosed = 'sync.reason.doctor_day_closed';
  static const String reasonDoctorDayFull = 'sync.reason.doctor_day_full';
  static const String reasonDoctorLeavesEarly = 'sync.reason.doctor_leaves_early';
  static const String reasonBranchNotAllowed = 'sync.reason.branch_not_allowed';
  static const String reasonAssigneeNotInBranch = 'sync.reason.assignee_not_in_branch';
  static const String reasonArrivalsStopped = 'sync.reason.arrivals_stopped';
  static const String reasonDoctorAway = 'sync.reason.doctor_away';
  static const String reasonDoctorStartsLate = 'sync.reason.doctor_starts_late';
  static const String reasonAbsenceRefused = 'sync.reason.absence_refused';
  static const String tableContacts = 'sync.table.contacts';
  static const String tableAppointments = 'sync.table.appointments';
  static const String tableQueueTickets = 'sync.table.queue_tickets';
  static const String tableQueueMoves = 'sync.table.queue_moves';
  static const String tablePayments = 'sync.table.payments';
  static const String tableInvoices = 'sync.table.invoices';
  static const String tableInvoiceLines = 'sync.table.invoice_lines';
  static const String tableInvoiceVoids = 'sync.table.invoice_voids';
  static const String tableExpenses = 'sync.table.expenses';
  static const String tableVisits = 'sync.table.visits';
  static const String tableVisitItems = 'sync.table.visit_items';
  static const String tableStaffTasks = 'sync.table.staff_tasks';
  static const String tableTaskRoutines = 'sync.table.task_routines';
  static const String tableReminderCalls = 'sync.table.reminder_calls';
  static const String tableCallItems = 'sync.table.call_items';
  static const String tableMoneyTasks = 'sync.table.money_tasks';
  static const String tableDoctors = 'sync.table.doctors';
  static const String tableDoctorAbsences = 'sync.table.doctor_absences';
  static const String tableDoctorDayStatus = 'sync.table.doctor_day_status';
  static const String tableDoctorSchedules = 'sync.table.doctor_schedules';
  static const String tableDoctorPeriods = 'sync.table.doctor_periods';
  static const String tableDoctorServices = 'sync.table.doctor_services';
  static const String tableCatalogItems = 'sync.table.catalog_items';
  static const String tableItemPrices = 'sync.table.item_prices';
  static const String tablePriceChanges = 'sync.table.price_changes';
  static const String tableCashAccounts = 'sync.table.cash_accounts';
  static const String tableCashIns = 'sync.table.cash_ins';
  static const String tableApprovals = 'sync.table.approvals';
  static const String tableEvents = 'sync.table.events';
  static const String tableAuditLog = 'sync.table.audit_log';
  static const String tableContactFlags = 'sync.table.contact_flags';
  static const String tablePatientFlags = 'sync.table.patient_flags';
  static const String tableContactAlerts = 'sync.table.contact_alerts';
  static const String tableTags = 'sync.table.tags';
  static const String tableContactTags = 'sync.table.contact_tags';
  static const String tableConversations = 'sync.table.conversations';
  static const String tableMessages = 'sync.table.messages';
  static const String tableOpportunities = 'sync.table.opportunities';
  static const String tableChannelConsents = 'sync.table.channel_consents';
  static const String tableConsentChanges = 'sync.table.consent_changes';
  static const String tableContactMerges = 'sync.table.contact_merges';
  static const String tablePaymentMethods = 'sync.table.payment_methods';
  static const String tablePayers = 'sync.table.payers';
  static const String tableDepartments = 'sync.table.departments';
  static const String tableOther = 'sync.table.other';
  static const String opPut = 'sync.op.put';
  static const String opPatch = 'sync.op.patch';
  static const String opDelete = 'sync.op.delete';
  static const String itemTitle = 'sync.item_title';
  static const String countTimes = 'sync.count_times';
  static const String amountOf = 'sync.amount_of';
  static const String onDate = 'sync.on_date';
  static const String lastAt = 'sync.last_at';
  static const String byWho = 'sync.by_who';
  static const String codeLine = 'sync.code_line';
  static const String recordsCount = 'sync.records_count';
  static const String sheetKind = 'sync.sheet.kind';
  static const String sheetWhich = 'sync.sheet.which';
  static const String sheetAction = 'sync.sheet.action';
  static const String sheetTimes = 'sync.sheet.times';
  static const String sheetLatest = 'sync.sheet.latest';
  static const String sheetCode = 'sync.sheet.code';
  static const String sheetNext = 'sync.sheet.next';
  static const String sheetFields = 'sync.sheet.fields';
  static const String sheetRecords = 'sync.sheet.records';
  static const String sheetNoFields = 'sync.sheet.no_fields';
  static const String sheetDismiss = 'sync.sheet.dismiss';
  static const String dismiss = 'sync.dismiss';
  static const String dismissed = 'sync.toast.dismissed';
  static const String dismissAll = 'sync.dismiss_all';
  static const String clearTitle = 'sync.clear.title';
  static const String clearBody = 'sync.clear.body';
  static const String clearConfirm = 'sync.clear.confirm';
  static const String clearDone = 'sync.toast.cleared_all';
  static const String groupRetried = 'sync.sheet.group_retried';
  static const String codeNotFound = 'sync.code.not_found';
  static const String codeInvalidInput = 'sync.code.invalid_input';
  static const String codeBadRow = 'sync.code.bad_row';
  static const String codeInvalidOp = 'sync.code.invalid_op';
  static const String codeActorMismatch = 'sync.code.actor_mismatch';
  static const String codeReasonRequired = 'sync.code.reason_required';
  static const String codeServerOnly = 'sync.code.server_only';
  static const String codeNotAuthor = 'sync.code.not_author';
  static const String codeDeviceRevoked = 'sync.code.device_revoked';
  static const String codeStaleDecision = 'sync.code.stale_decision';
  static const String codeAlreadyDecided = 'sync.code.already_decided';
  static const String codeVersionConflict = 'sync.code.version_conflict';
  static const String codeDeleteNotAllowed = 'sync.code.delete_not_allowed';
  static const String codeInsertOnly = 'sync.code.insert_only';
  static const String code_42501 = 'sync.code.42501';
  static const String code_23505 = 'sync.code.23505';
  static const String code_23503 = 'sync.code.23503';
  static const String code_23502 = 'sync.code.23502';
  static const String code_23514 = 'sync.code.23514';
  static const String codeClockOff = 'sync.code.clock_off';
  static const String codeOther = 'sync.code.other';
  static const String nextPermission = 'sync.next.permission';
  static const String nextSignin = 'sync.next.signin';
  static const String nextAccount = 'sync.next.account';
  static const String nextElsewhere = 'sync.next.elsewhere';
  static const String nextValue = 'sync.next.value';
  static const String nextDevice = 'sync.next.device';
  static const String nextClock = 'sync.next.clock';
  static const String nextGeneric = 'sync.next.generic';

  /// Tables that have a word of their own (`sync.table.<table>`); any other reads as "Record".
  static const Set<String> _tables = <String>{
    'contacts',
    'appointments',
    'queue_tickets',
    'queue_moves',
    'payments',
    'invoices',
    'invoice_lines',
    'invoice_voids',
    'expenses',
    'visits',
    'visit_items',
    'staff_tasks',
    'task_routines',
    'reminder_calls',
    'call_items',
    'money_tasks',
    'doctors',
    'doctor_absences',
    'doctor_day_status',
    'doctor_schedules',
    'doctor_periods',
    'doctor_services',
    'catalog_items',
    'item_prices',
    'price_changes',
    'cash_accounts',
    'cash_ins',
    'approvals',
    'events',
    'audit_log',
    'contact_flags',
    'patient_flags',
    'contact_alerts',
    'tags',
    'contact_tags',
    'conversations',
    'messages',
    'opportunities',
    'channel_consents',
    'consent_changes',
    'contact_merges',
    'payment_methods',
    'payers',
    'departments',
  };

  /// What kind of record a table holds, in words.
  static String tableKey(String table) =>
      _tables.contains(table) ? 'sync.table.$table' : tableOther;

  /// What was done to the record: `PUT` added, `PATCH` changed, `DELETE` removed.
  static String opKey(String op) => switch (op.toUpperCase()) {
    'PUT' => opPut,
    'DELETE' => opDelete,
    _ => opPatch,
  };

  /// The clinic's own codes that have a plain sentence (`sync.code.<code>`).
  static const Set<String> _codes = <String>{
    'not_found',
    'invalid_input',
    'bad_row',
    'invalid_op',
    'actor_mismatch',
    'reason_required',
    'server_only',
    'not_author',
    'device_revoked',
    'stale_decision',
    'already_decided',
    'version_conflict',
    'delete_not_allowed',
    'insert_only',
    '42501',
    '23505',
    '23503',
    '23502',
    '23514',
    'clock_off',
    'other',
  };

  /// Reasons that only say "the clinic refused it": the clinic's own code says more.
  static const Set<String> _vague = <String>{
    'refused_by_server',
    'invalid_value',
    'could_not_send',
  };

  /// The key of the plain sentence for why a change was refused: the clinic's code when it has one
  /// and the reason is vague, else the reason's own sentence.
  static String plainReasonKey(String reasonCode, String? serverCode) {
    final String code = (serverCode ?? '').trim();
    if (_vague.contains(reasonCode) && _codes.contains(code)) {
      return 'sync.code.$code';
    }
    return reasonKey(reasonCode);
  }

  /// What to do next, as one of the `sync.next.*` sentences.
  static String nextKey(String reasonCode, String? serverCode) {
    final String code = (serverCode ?? '').trim();
    if (code == 'device_revoked') {
      return nextDevice;
    }
    if (code == 'clock_off') {
      return nextClock;
    }
    if (<String>{
      'stale_decision',
      'already_decided',
      'version_conflict',
      'not_found',
    }.contains(code)) {
      return nextElsewhere;
    }
    if (code == '42501') {
      return nextPermission;
    }
    return switch (reasonCode) {
      'not_allowed' ||
      'booking_forbidden' ||
      'overbook_forbidden' ||
      'approval_not_allowed' ||
      'branch_not_allowed' => nextPermission,
      'member_session_missing' => nextSignin,
      'member_session_ended' => nextAccount,
      'stale_transition' || 'bad_transition' || 'contact_merged' => nextElsewhere,
      'invalid_value' ||
      'pregnancy_needs_female' ||
      'immutable_field' ||
      'assignee_not_in_branch' ||
      'doctor_day_closed' ||
      'doctor_day_full' ||
      'doctor_leaves_early' ||
      'doctor_away' ||
      'doctor_starts_late' ||
      'walk_in_only' ||
      'absence_refused' => nextValue,
      _ => nextGeneric,
    };
  }
}
