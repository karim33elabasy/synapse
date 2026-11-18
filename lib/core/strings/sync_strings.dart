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
}
