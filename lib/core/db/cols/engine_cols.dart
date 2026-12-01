/// Columns of the rules and flows engine (specs/017). Never write a column name as a literal elsewhere.
library;

/// One row per clinic: quiet hours, weekly limits, the spending cap and the owner's spend line, test numbers and
/// the clinic's emergency stop. The cap and the spend columns are written by the server only.
abstract class MessagingSettingsCols {
  static const String quietFrom = 'quiet_from';
  static const String quietTo = 'quiet_to';
  static const String weeklyCap = 'weekly_cap';
  static const String weeklyMarketingCap = 'weekly_marketing_cap';
  static const String dailySpendCapUsdMicro = 'daily_spend_cap_usd_micro';
  static const String spendTodayUsdMicro = 'spend_today_usd_micro';
  static const String spendMonthUsdMicro = 'spend_month_usd_micro';
  static const String spendDay = 'spend_day';
  static const String testNumbers = 'test_numbers';
  static const String enginePaused = 'engine_paused';
  static const String enginePausedReason = 'engine_paused_reason';
  static const String rateNowUsed = 'rate_now_used';
  static const String rateNowDay = 'rate_now_day';
}

abstract class MessageTemplatesCols {
  static const String key = 'key';
  static const String version = 'version';
  static const String kind = 'kind';
  static const String category = 'category';
  static const String language = 'language';
  static const String nameEn = 'name_en';
  static const String nameAr = 'name_ar';
  static const String descriptionEn = 'description_en';
  static const String descriptionAr = 'description_ar';
  static const String headerText = 'header_text';
  static const String body = 'body';
  static const String footer = 'footer';
  static const String buttons = 'buttons';
  static const String variableFallbacks = 'variable_fallbacks';
  static const String departmentId = 'department_id';
  static const String subSpecialty = 'sub_specialty';
  static const String status = 'status';
  static const String statusReason = 'status_reason';
  static const String statusAt = 'status_at';
  static const String quality = 'quality';
  static const String metaTemplateId = 'meta_template_id';
  static const String submittedBy = 'submitted_by';
  static const String submittedAt = 'submitted_at';
  static const String replacesId = 'replaces_id';
  static const String presetId = 'preset_id';
}

abstract class FlowsCols {
  static const String key = 'key';
  static const String nameEn = 'name_en';
  static const String nameAr = 'name_ar';
  static const String descriptionEn = 'description_en';
  static const String descriptionAr = 'description_ar';
  static const String departmentId = 'department_id';
  static const String subSpecialty = 'sub_specialty';
  static const String kind = 'kind';
  static const String priority = 'priority';
  static const String state = 'state';
  static const String currentVersionId = 'current_version_id';
  static const String draftVersionId = 'draft_version_id';
  static const String reentry = 'reentry';
  static const String reentryDays = 'reentry_days';
  static const String dailyEntryCap = 'daily_entry_cap';
  static const String replyStops = 'reply_stops';
  static const String goalEvent = 'goal_event';
  static const String goalConditions = 'goal_conditions';
  static const String activationProblem = 'activation_problem';
  static const String presetId = 'preset_id';
  static const String activatedAt = 'activated_at';
  static const String activatedBy = 'activated_by';
  // Report group (specs/019 R14): new_leads, bring_back, next_treatment, care. Written by automation.manage through
  // merge_row; by and at are the server's.
  static const String reportGroup = 'report_group';
  static const String reportGroupBy = 'report_group_by';
  static const String reportGroupAt = 'report_group_at';
}

abstract class FlowVersionsCols {
  static const String flowId = 'flow_id';
  static const String versionNo = 'version_no';
  static const String firstStepId = 'first_step_id';
  static const String publishedAt = 'published_at';
  static const String note = 'note';
}

abstract class FlowStepsCols {
  static const String versionId = 'version_id';
  static const String stepKey = 'step_key';
  static const String sort = 'sort';
  static const String kind = 'kind';
  static const String nextStepId = 'next_step_id';
  static const String elseStepId = 'else_step_id';
  static const String method = 'method';
  static const String fallback1 = 'fallback1';
  static const String fallback2 = 'fallback2';
  static const String templateId = 'template_id';
  static const String sessionTemplateId = 'session_template_id';
  static const String notAfterMinutes = 'not_after_minutes';
  static const String notAfterAnchor = 'not_after_anchor';
  static const String waitKind = 'wait_kind';
  static const String waitMinutes = 'wait_minutes';
  static const String waitEvent = 'wait_event';
  static const String waitMaxMinutes = 'wait_max_minutes';
  static const String waitAtMinute = 'wait_at_minute';
  static const String condition = 'condition';
  static const String tagId = 'tag_id';
  static const String tagAction = 'tag_action';
  static const String tagDays = 'tag_days';
  static const String stage = 'stage';
  static const String subjectItemId = 'subject_item_id';
  static const String taskTitleEn = 'task_title_en';
  static const String taskTitleAr = 'task_title_ar';
  static const String taskRoleId = 'task_role_id';
  static const String notifyRoleId = 'notify_role_id';
  static const String notifyMemberId = 'notify_member_id';
  static const String notifyTextEn = 'notify_text_en';
  static const String notifyTextAr = 'notify_text_ar';
  static const String splitPercent = 'split_percent';
  static const String targetFlowId = 'target_flow_id';
}

abstract class RulesCols {
  static const String key = 'key';
  static const String nameEn = 'name_en';
  static const String nameAr = 'name_ar';
  static const String descriptionEn = 'description_en';
  static const String descriptionAr = 'description_ar';
  static const String departmentId = 'department_id';
  static const String subSpecialty = 'sub_specialty';
  static const String owner = 'owner';
  static const String priority = 'priority';
  static const String state = 'state';
  static const String eventKey = 'event_key';
  static const String eventItemId = 'event_item_id';
  static const String conditions = 'conditions';
  static const String actions = 'actions';
  static const String backfillDays = 'backfill_days';
  static const String activationProblem = 'activation_problem';
  static const String fired30d = 'fired_30d';
  static const String lastFiredAt = 'last_fired_at';
  static const String presetId = 'preset_id';
}

/// A call for reception from a flow or a rule. A PC writes only the outcome (merge_row).
abstract class FlowTasksCols {
  static const String runId = 'run_id';
  static const String sendId = 'send_id';
  static const String ruleId = 'rule_id';
  static const String contactId = 'contact_id';
  static const String kind = 'kind';
  static const String titleEn = 'title_en';
  static const String titleAr = 'title_ar';
  static const String note = 'note';
  static const String roleId = 'role_id';
  static const String dueAt = 'due_at';
  static const String status = 'status';
  static const String outcome = 'outcome';
  static const String outcomeNote = 'outcome_note';
  static const String doneBy = 'done_by';
  static const String doneAt = 'done_at';

  /// The flow that asked for the task (filled by the server from the run).
  static const String flowId = 'flow_id';

  /// The Growth suggestion that made the task (specs/019 FR-037), or null for a flow's task. A PC may insert a call
  /// task with it (merge_row, reports.growth); the server keeps one open task per person and suggestion.
  static const String suggestionKey = 'suggestion_key';

  /// What a `web_request` task carries (specs/024): `{submission_id, page, name, phone, doctor_id, item_id, day}`.
  static const String data = 'data';
}

/// One person inside one flow version (downloaded for `automation.view`; written by the server only).
abstract class FlowRunsCols {
  static const String flowId = 'flow_id';
  static const String versionId = 'version_id';
  static const String contactId = 'contact_id';
  static const String identityId = 'identity_id';
  static const String status = 'status';
  static const String kind = 'kind';
  static const String priority = 'priority';
  static const String currentStepId = 'current_step_id';
  static const String nextAt = 'next_at';
  static const String waitingFor = 'waiting_for';
  static const String subjectKind = 'subject_kind';
  static const String subjectId = 'subject_id';
  static const String subjectAt = 'subject_at';
  static const String splitSide = 'split_side';
  static const String isTest = 'is_test';
  static const String testLog = 'test_log';

  /// The run's skipped, expired and failed sends with their reason (last 30), for the profile's timeline.
  static const String sendLog = 'send_log';
  static const String enteredAt = 'entered_at';
  static const String endedAt = 'ended_at';
  static const String endReason = 'end_reason';
  static const String enteredBy = 'entered_by';
  static const String enteredByRef = 'entered_by_ref';
  // Specs/019 R5: the flow's group at entry, the milestones, and "real run of the last 200 days" (server only).
  static const String reportGroup = 'report_group';
  static const String reachedAt = 'reached_at';
  static const String stoppedAt = 'stopped_at';
  static const String inReports = 'in_reports';
}

/// The flow screen's numbers per step and day (written by the server only).
abstract class FlowStepStatsCols {
  static const String flowId = 'flow_id';
  static const String versionId = 'version_id';
  static const String stepId = 'step_id';
  static const String day = 'day';
  static const String splitSide = 'split_side';
  static const String entered = 'entered';
  static const String sent = 'sent';
  static const String delivered = 'delivered';
  static const String read = 'read';
  static const String replied = 'replied';
  static const String failed = 'failed';
  static const String skipped = 'skipped';
  static const String expired = 'expired';
  static const String booked = 'booked';
  static const String paidMinor = 'paid_minor';
  static const String costUsdMicro = 'cost_usd_micro';
  static const String freeCount = 'free_count';
  // Specs/019: people who wrote "stop" or became not interested within 72 hours of this step's send.
  static const String stopped = 'stopped';
}

/// Meta's prices (global, downloaded through the platform stream).
abstract class PriceTableCols {
  static const String country = 'country';
  static const String category = 'category';
  static const String usdMicro = 'usd_micro';
  static const String validFrom = 'valid_from';
  static const String note = 'note';
}

/// The presets catalogue (global; the content is fetched online by the Synapse team).
abstract class PresetsCols {
  static const String key = 'key';
  static const String kind = 'kind';
  static const String nameEn = 'name_en';
  static const String nameAr = 'name_ar';
  static const String descriptionEn = 'description_en';
  static const String descriptionAr = 'description_ar';
  static const String departmentHint = 'department_hint';
  static const String countryHint = 'country_hint';
  static const String version = 'version';
}
