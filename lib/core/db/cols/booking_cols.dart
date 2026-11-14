// Column names of the booking and queue tables (slice 004). Keep in step with the server migrations.

abstract class DoctorBookingSettingsCols {
  static const String doctorId = 'doctor_id';
  static const String mode = 'mode';
  static const String queueRule = 'queue_rule';
  static const String defaultMinutes = 'default_minutes';
  static const String maxPerPeriod = 'max_per_period';
  static const String allowOver = 'allow_over';
  static const String lateAfterMin = 'late_after_min';
  static const String followUpDays = 'follow_up_days';

  /// Null = the doctor follows the specialty's (or the clinic's) follow-up policy.
  static const String followUpMode = 'follow_up_mode';
  static const String followUpFee = 'follow_up_fee';
  static const String followUpMaxFree = 'follow_up_max_free';
}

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
}
