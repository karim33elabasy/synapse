// Column names of the booking and queue tables (slice 004). Keep in step with the server migrations.

abstract class AppointmentsCols {
  static const String branchId = 'branch_id';
  static const String doctorId = 'doctor_id';
  static const String contactId = 'contact_id';
  static const String itemId = 'item_id';
  static const String kind = 'kind';
  static const String source = 'source';
  static const String date = 'date';
  static const String starts = 'starts';
  static const String ends = 'ends';
  static const String status = 'status';
  static const String cancelReasonCode = 'cancel_reason_code';
  static const String cancelReasonText = 'cancel_reason_text';
  static const String confirmState = 'confirm_state';
  static const String confirmAt = 'confirm_at';
  static const String confirmBy = 'confirm_by';
  static const String notes = 'notes';

  /// The visit this follow-up follows; null for a new visit.
  static const String followUpOf = 'follow_up_of';

  /// The type the system suggested when it was booked (reception may have chosen another).
  static const String kindSuggested = 'kind_suggested';

  // Slice 010: booking policy, numbering and overbooking.
  static const String bookingMode = 'booking_mode';
  static const String periodId = 'period_id';
  static const String bookingNo = 'booking_no';
  static const String policySnapshot = 'policy_snapshot';
  static const String isExtra = 'is_extra';
  static const String extraReasonCode = 'extra_reason_code';
  static const String extraReasonText = 'extra_reason_text';
  static const String extraBy = 'extra_by';
  static const String extraApprovedBy = 'extra_approved_by';
  static const String extraApprovalId = 'extra_approval_id';

  /// A website request's held place (specs/024 FR-034a): how it counts and when it expires (server-set).
  static const String holdCounts = 'hold_counts';
  static const String holdExpiresAt = 'hold_expires_at';
}

abstract class QueueTicketsCols {
  static const String appointmentId = 'appointment_id';
  static const String branchId = 'branch_id';
  static const String doctorId = 'doctor_id';
  static const String contactId = 'contact_id';
  static const String date = 'date';
  static const String ticketNo = 'ticket_no';
  static const String dueKey = 'due_key';
  static const String urgent = 'urgent';
  static const String bookedOnTime = 'booked_on_time';
  static const String pinned = 'pinned';
  static const String status = 'status';
  static const String arrivedAt = 'arrived_at';
  static const String calledAt = 'called_at';
  static const String inRoomAt = 'in_room_at';
  static const String doneAt = 'done_at';
  static const String lateReason = 'late_reason';
  static const String bookingNo = 'booking_no';

  /// How many times today the patient was called and was not there ("Not here").
  static const String missCount = 'miss_count';

  /// Upload-only marker (not a server column; merge_row reads it from the patch): this change
  /// undoes the move out of done/left, so the server accepts it. Slice 010 Undo.
  static const String undoOf = 'undo_of';
}

abstract class QueueMovesCols {
  static const String ticketId = 'ticket_id';
  static const String appointmentId = 'appointment_id';
  static const String action = 'action';
  static const String fromKey = 'from_key';
  static const String toKey = 'to_key';
  static const String reasonCode = 'reason_code';
  static const String reasonText = 'reason_text';
  static const String movedBy = 'moved_by';
  static const String at = 'at';

  /// A step's "before": `{"from": {ticket columns}, "to": "<status after>"}` (queue flow review).
  static const String snapshot = 'snapshot';

  /// For `step_undone`: the step row it reverted.
  static const String undoes = 'undoes';

  /// One id shared by every row one desk action wrote (review E item 11).
  static const String actionId = 'action_id';

  /// For `step_undone` rows of an action undo: the action it reverted (the server lets it happen once).
  static const String undoesAction = 'undoes_action';
}
