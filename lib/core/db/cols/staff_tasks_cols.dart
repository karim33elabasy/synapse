// Column names of task_routines, staff_tasks and reminder_calls (beta: staff tasks and reminder
// calls).

/// Shared by a routine and a task: what to do, for whom and when.
abstract class TaskCols {
  static const String branchId = 'branch_id';
  static const String title = 'title';
  static const String note = 'note';

  /// `member`, `role` or `branch`.
  static const String assignTo = 'assign_to';
  static const String assigneeMemberId = 'assignee_member_id';
  static const String assigneeRoleId = 'assignee_role_id';

  /// Minutes since midnight, or null for "any time today".
  static const String dueMin = 'due_min';
  static const String urgent = 'urgent';
}

abstract class TaskRoutinesCols {
  /// JSON array of ISO weekdays (1 Monday .. 7 Sunday); empty = every day.
  static const String weekdays = 'weekdays';
  static const String isActive = 'is_active';
  static const String startsOn = 'starts_on';
  static const String endsOn = 'ends_on';
}

abstract class StaffTasksCols {
  static const String routineId = 'routine_id';
  static const String dueDate = 'due_date';

  /// `open`, `done`, `problem` or `cancelled`.
  static const String status = 'status';
  static const String doneBy = 'done_by';
  static const String doneAt = 'done_at';
  static const String problemNote = 'problem_note';
}

abstract class ReminderCallsCols {
  static const String branchId = 'branch_id';
  static const String appointmentId = 'appointment_id';
  static const String contactId = 'contact_id';

  /// `before_1_days`, `after_2_hours`…: the clinic's reminder rule.
  static const String ruleKey = 'rule_key';

  /// `reached`, `no_answer`, `changed` or `cancelled`.
  static const String outcome = 'outcome';
  static const String note = 'note';
  static const String calledBy = 'called_by';
  static const String calledAt = 'called_at';

  /// The call item an attempt belongs to (rule key `doctor_absent`); null for reminder calls.
  static const String callItemId = 'call_item_id';
}

/// Column names of call_items: one patient to phone after a change (a doctor not available).
abstract class CallItemsCols {
  static const String branchId = 'branch_id';
  static const String appointmentId = 'appointment_id';
  static const String contactId = 'contact_id';

  /// `doctor_absent`.
  static const String reason = 'reason';

  /// The doctor_day_status row behind it.
  static const String sourceId = 'source_id';
  static const String doctorId = 'doctor_id';
  static const String date = 'date';

  /// `cancelled`, `sent_home`, `other_doctor`, `later`, `not_changed`, `substitute` or
  /// `starts_later`.
  static const String change = 'change';
  static const String newDoctorId = 'new_doctor_id';
  static const String newDate = 'new_date';
  static const String newStartsMin = 'new_starts_min';

  /// The booking as it was before the change (its day and time), for "Was: Dr X, 5:00 pm".
  static const String wasDate = 'was_date';
  static const String wasStartsMin = 'was_starts_min';

  /// `open` or `closed` (the absence was undone, or the call is over).
  static const String status = 'status';

  /// specs/011 US3: the absence the call is about (null for the old "Dr X today" calls).
  static const String absenceId = 'absence_id';

  /// `<absence>|<contact>`: one call per patient for all their bookings in the absence.
  static const String groupKey = 'group_key';

  /// `told`, `no_answer`, `wrong_number`, `could_not_reach` or `not_needed`; null while open.
  static const String outcome = 'outcome';

  /// The list price with the absent doctor and with the new one (piastres), from the decision.
  static const String oldPriceMinor = 'old_price_minor';
  static const String newPriceMinor = 'new_price_minor';
}

/// `money_tasks`: the money of a moved or sent-home patient waiting for a manager (specs/011).
abstract class MoneyTasksCols {
  static const String branchId = 'branch_id';
  static const String appointmentId = 'appointment_id';
  static const String contactId = 'contact_id';

  /// `refund`, `keep_credit`, `collect_difference` or `refund_difference`.
  static const String choice = 'choice';
  static const String differenceMinor = 'difference_minor';

  /// JSON: payments, invoice_ids, currency and the approvals asked (asks).
  static const String plan = 'plan';
  static const String reasonText = 'reason_text';
  static const String requestedBy = 'requested_by';

  /// `waiting`, `done` or `dropped`.
  static const String status = 'status';
  static const String doneBy = 'done_by';
  static const String doneAt = 'done_at';
}
