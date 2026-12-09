/// Table names. Never write a table name as a literal elsewhere.
abstract class Tables {
  // Synced, shared with the clinic.
  static const String contacts = 'contacts';
  static const String events = 'events';
  static const String auditLog = 'audit_log';

  /// Wrong PINs and other security notes (review D item 9): written here insert-only, uploaded, never downloaded.
  static const String securityEvents = 'security_events';
  // Synced, read-only on the PC (written on the server by functions).
  static const String organizations = 'organizations';
  static const String branches = 'branches';
  static const String roles = 'roles';
  static const String members = 'members';
  static const String devices = 'devices';
  // Slice 003: services, prices and doctors. Mergeable ones are written through merge_row.
  static const String departments = 'departments';
  static const String catalogItems = 'catalog_items';
  static const String itemPrices = 'item_prices';
  static const String priceChanges = 'price_changes';
  static const String doctors = 'doctors';
  static const String doctorServices = 'doctor_services';

  /// Services a visit is charged automatically (phase 2): per specialty or per doctor.
  static const String visitChargeRules = 'visit_charge_rules';

  /// The clinic's pronunciation dictionary for the caller voice (phase 3), through merge_row (tts.words).
  static const String spokenWords = 'spoken_words';
  static const String doctorSchedules = 'doctor_schedules';
  static const String doctorPeriods = 'doctor_periods';
  // Slice 004: booking and the queue. queue_moves is insert-only.
  static const String bookingPolicySettings = 'booking_policy_settings';
  static const String roomSignals = 'room_signals';
  // Doctor absence (specs/011): one doctor's override for one day (closed, limited, leaves, absent).
  static const String doctorDayStatus = 'doctor_day_status';
  // One record per absence above its day rows (specs/011 US1), written through merge_row.
  static const String doctorAbsences = 'doctor_absences';
  // The choice made for each affected booking (specs/011 US2): insert-only.
  static const String absenceDecisions = 'absence_decisions';
  static const String bookingConflicts = 'booking_conflicts';
  static const String appointments = 'appointments';
  static const String queueTickets = 'queue_tickets';
  static const String queueMoves = 'queue_moves';
  // Slice 005: visits and money. Invoices, lines, voids and payments are insert-only (record_money);
  // review_flags is made on the server and only downloaded.
  static const String paymentMethods = 'payment_methods';
  static const String visits = 'visits';
  static const String visitItems = 'visit_items';
  static const String invoices = 'invoices';
  static const String invoiceLines = 'invoice_lines';
  static const String invoiceVoids = 'invoice_voids';
  static const String payments = 'payments';
  static const String reviewFlags = 'review_flags';
  // Slice 006: the cash day. Days, closings and transfers are insert-only (record_money); accounts merge.
  static const String cashAccounts = 'cash_accounts';
  static const String cashDays = 'cash_days';
  static const String cashDayClosings = 'cash_day_closings';
  static const String cashTransfers = 'cash_transfers';
  // Slice 007: approvals merge (merge_row); the PIN attempt counter never leaves the PC.
  static const String approvals = 'approvals';
  static const String approvalPinAttempts = 'approval_pin_attempts';
  // Slice 008: the licence. Both are downloaded only. The PC never writes or uploads them.
  static const String subscriptions = 'subscriptions';
  static const String platformSettings = 'platform_settings';
  // Slice 009: the full patient profile. Merges and consent changes are insert-only.
  static const String contactAlerts = 'contact_alerts';
  static const String payers = 'payers';
  static const String patientFlags = 'patient_flags';
  static const String contactFlags = 'contact_flags';
  static const String channelConsents = 'channel_consents';

  /// specs/031: the primary owner of each number. Downloaded only.
  static const String phoneOwners = 'phone_owners';

  /// specs/031: treatment plans and their steps (merge_row, visits.record).
  static const String treatmentPlans = 'treatment_plans';
  static const String treatmentPlanItems = 'treatment_plan_items';

  /// specs/031 W-12: files of a patient (X-rays, photos, consent forms); merge_row, patients.edit or visits.record.
  static const String patientFiles = 'patient_files';
  static const String consentChanges = 'consent_changes';
  static const String contactMerges = 'contact_merges';
  // Staff tasks and reminder calls (beta): all three merge through merge_row.
  static const String taskRoutines = 'task_routines';
  static const String staffTasks = 'staff_tasks';
  static const String reminderCalls = 'reminder_calls';
  // Calls after a change (a doctor not available): one row per patient to phone (merge_row).
  static const String callItems = 'call_items';
  static const String moneyTasks = 'money_tasks';
  // Guided steps (specs/013): a step ticked by hand or skipped (merge_row).
  static const String guideMarks = 'guide_marks';
  // Expenses (specs/014): categories and templates merge through merge_row; expenses are money rows
  // sent through record_expense (insert-only).
  static const String expenseCategories = 'expense_categories';
  static const String expenseTemplates = 'expense_templates';
  static const String expenses = 'expenses';

  // Vendors (accounts round): the card merges through merge_row; bills on account are money rows sent
  // through record_vendor_bill (insert-only).
  static const String vendors = 'vendors';
  static const String vendorBills = 'vendor_bills';
  // Instalment agreements (specs/032 §D): the agreement and its instalments in one row, sent through
  // save_payment_schedule (billing.collect or billing.issue). Collections stay ordinary payments.
  static const String paymentSchedules = 'payment_schedules';
  // Doctor pay (specs/015): plans, rules and shift marks merge through merge_row; earnings go
  // through record_doctor_earnings and money rows through record_doctor_money (both insert-only).
  static const String doctorPayPlans = 'doctor_pay_plans';
  static const String doctorPayRules = 'doctor_pay_rules';
  static const String doctorShiftsWorked = 'doctor_shifts_worked';
  static const String doctorEarnings = 'doctor_earnings';
  static const String doctorMoney = 'doctor_money';
  // Phase 4 (review C items 18, 20): pay orders merge through merge_row; cash-ins, their owner
  // confirmations and late bill photos are insert-only.
  static const String doctorPayOrders = 'doctor_pay_orders';
  static const String cashIns = 'cash_ins';
  static const String cashInConfirms = 'cash_in_confirms';
  static const String expenseAttachments = 'expense_attachments';
  // Growth engine (specs/016). Tags, opportunities and engagement settings merge through merge_row;
  // conversations and channel connections take only a few columns from devices (merge_row); contact tags
  // go through tag_contact / untag_contact; messages only as manual ones (record_manual_message).
  // Identities, ad touches and app config are made on the server and only downloaded.
  static const String channelConnections = 'channel_connections';
  static const String channelIdentities = 'channel_identities';
  static const String adTouches = 'ad_touches';
  static const String conversations = 'conversations';
  static const String messages = 'messages';
  static const String opportunities = 'opportunities';
  static const String tags = 'tags';
  static const String contactTags = 'contact_tags';

  /// "This lead is that patient" (specs/016 T032): written on the PC, sent by the connector as a
  /// `link_lead` call in the order it was made (after the patient it names), never downloaded.
  /// Works offline: the row waits in the upload queue like any other change.
  static const String leadLinks = 'lead_links';
  static const String engagementSettings = 'engagement_settings';
  static const String appConfig = 'app_config';
  // Rules and flows engine (specs/017). Messaging settings, templates, flows, their versions and steps, and rules
  // merge through merge_row (automation.manage); a flow task takes only its outcome from a PC (inbox.reply).
  // Runs, step numbers, prices and the presets catalogue are made on the server and only downloaded.
  static const String messagingSettings = 'messaging_settings';
  static const String messageTemplates = 'message_templates';
  static const String flows = 'flows';
  static const String flowVersions = 'flow_versions';
  static const String flowSteps = 'flow_steps';
  static const String rules = 'rules';
  static const String flowTasks = 'flow_tasks';
  static const String flowRuns = 'flow_runs';
  static const String flowStepStats = 'flow_step_stats';
  static const String priceTable = 'price_table';
  static const String presets = 'presets';
  // Ad spend and the ad-to-cash report (specs/018). Only ad_settings.send_outcomes goes up (merge_row,
  // reports.money_ads); the rest is made on the server and only downloaded. Spend, objects and rates reach only
  // members whose role holds reports.money_ads.
  static const String adSettings = 'ad_settings';
  static const String adAccounts = 'ad_accounts';
  static const String adObjects = 'ad_objects';
  static const String adSpendDays = 'ad_spend_days';
  static const String adFxRates = 'ad_fx_rates';
  // Growth reports (specs/019). A PC writes only an alert's hidden_until / hidden_by and inserts suggestion marks
  // (merge_row); months, alerts, weekly reports and settings are made on the server and only downloaded.
  static const String growthSettings = 'growth_settings';
  static const String growthMonths = 'growth_months';
  static const String growthAlerts = 'growth_alerts';
  static const String growthSuggestionMarks = 'growth_suggestion_marks';
  static const String growthWeeklyReports = 'growth_weekly_reports';
  // Never leave the PC.
  static const String localCounters = 'local_counters';
  static const String deviceSettings = 'device_settings';
  static const String memberSessions = 'member_sessions';
  static const String deviceRegistration = 'device_registration';
  static const String syncIssues = 'sync_issues';
  static const String guidedSteps = 'guided_steps';
  static const String uploadQueue = 'upload_queue';
  static const String inboxAlertMarks = 'inbox_alert_marks';

  /// Tables whose rows are deleted when they end (only the active tags of a person; history keeps
  /// the fact on the server, data-model.md). Every other row is soft-deleted.
  static const Set<String> hardDeletable = <String>{contactTags};

  /// Tables the PC writes and uploads. Each write carries `_metadata` naming its author.
  static const Set<String> withMetadata = <String>{
    contacts,
    treatmentPlans,
    treatmentPlanItems,
    patientFiles,
    contactAlerts,
    payers,
    patientFlags,
    contactFlags,
    channelConsents,
    events,
    auditLog,
    departments,
    catalogItems,
    itemPrices,
    priceChanges,
    doctors,
    doctorServices,
    visitChargeRules,
    spokenWords,
    doctorSchedules,
    doctorPeriods,
    roomSignals,
    doctorDayStatus,
    doctorAbsences,
    absenceDecisions,
    appointments,
    queueTickets,
    queueMoves,
    paymentMethods,
    visits,
    visitItems,
    invoices,
    invoiceLines,
    invoiceVoids,
    payments,
    cashAccounts,
    cashDays,
    cashDayClosings,
    cashTransfers,
    approvals,
    taskRoutines,
    staffTasks,
    reminderCalls,
    callItems,
    moneyTasks,
    guideMarks,
    expenseCategories,
    expenseTemplates,
    expenses,
    doctorPayPlans,
    doctorPayRules,
    doctorShiftsWorked,
    doctorEarnings,
    doctorMoney,
    doctorPayOrders,
    cashIns,
    cashInConfirms,
    expenseAttachments,
    vendors,
    vendorBills,
    channelConnections,
    conversations,
    messages,
    opportunities,
    leadLinks,
    tags,
    contactTags,
    engagementSettings,
    messagingSettings,
    messageTemplates,
    flows,
    flowVersions,
    flowSteps,
    rules,
    flowTasks,
    adSettings,
    growthAlerts,
    growthSuggestionMarks,
  };
}
