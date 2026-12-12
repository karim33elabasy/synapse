/// Permission keys checked in this slice. Stored as data in `roles.permissions`.
enum Permission {
  patientsView('patients.view'),
  patientsCreate('patients.create'),
  patientsEdit('patients.edit'),
  patientsAlertsView('patients.alerts.view'),

  /// The patient's files: X-rays, photos, consent forms, lab slips (specs/031 decision B). Off for the accountant and
  /// cashier presets; adding one also needs patients.edit or visits.record.
  patientsFiles('patients.files'),
  patientsMerge('patients.merge'),
  devicesRegister('devices.register'),
  staffManage('staff.manage'),

  /// Change what each role may do (review D item 21; split from staff.manage).
  rolesEdit('roles.edit'),

  /// Settings › Devices: see, rename and remove the clinic's PCs (review D item 19).
  devicesManage('devices.manage'),
  tasksManage('tasks.manage'),
  settingsClinic('settings.clinic'),
  syncDiscard('sync.discard'),
  catalogManage('catalog.manage'),
  doctorsManage('doctors.manage'),
  appointmentsManage('appointments.manage'),

  /// Record, change and end a doctor's absence (specs/011).
  doctorsAbsence('doctors.absence'),
  appointmentsOverbook('appointments.overbook'),
  bookingSettings('booking.settings'),

  /// Change how patients book online: the presets and the online settings (specs/024 US8).
  bookingOnlineSettings('booking.online_settings'),
  roomUse('room.use'),
  queueManage('queue.manage'),

  /// Teach the caller voice how a word is said, for the whole clinic (phase 3, review A item 10).
  ttsWords('tts.words'),
  visitsRecord('visits.record'),

  /// «تسجيل زيارة فاتت»: a visit of a past day (the system was down); a reason, and the owner is told.
  visitsRecordPast('visits.record_past'),
  billingCollect('billing.collect'),

  /// Issue invoices: record a visit's charged services and its invoice, never its clinical content
  /// (notes, diagnoses, follow-up). The cashier's default (readiness D3).
  billingIssue('billing.issue'),
  billingVoid('billing.void'),
  billingRefund('billing.refund'),
  billingReview('billing.review'),

  /// Charge a price other than the list price at checkout (review D item 21).
  billingPriceEdit('billing.price_edit'),
  cashManage('cash.manage'),
  cashOversee('cash.oversee'),
  expensesRecord('expenses.record'),
  expensesManage('expenses.manage'),

  /// Add, rename and order the expense categories (review D item 21; split from expenses.manage).
  expensesCategories('expenses.categories'),

  /// Pay a doctor within the balance (specs/015).
  doctorsPay('doctors.pay'),

  /// Send month-end pay orders to reception (review C item 20).
  doctorsPayOrders('doctors.pay_orders'),

  /// See every doctor's share, earnings and balance (QA fix B, F17). Without it the Money tab shows only
  /// "To pay today" (the approved pay orders) and the server sends no earnings rows to this PC.
  doctorsEarnings('doctors.earnings'),

  /// Put money into the drawer with a reason (review C item 20); the owner confirms it.
  cashCashIn('cash.cash_in'),

  /// The Reports tab and the day's summary (specs/015).
  reportsView('reports.view'),

  /// Download a report as an Excel file (review D item 21): the data leaves the app.
  reportsExport('reports.export'),

  /// Ad spend, costs, ROAS and money per ad (specs/018): Reports › From ad to cash and the owner's "send outcomes"
  /// switch. Only the owner and the Synapse team hold it; no custom role may (the server refuses it).
  reportsMoneyAds('reports.money_ads'),

  /// The Growth section without money (specs/019): dashboard, funnel, flows and messages, alerts and suggestions of
  /// its audience. Any role may hold it, but only with inbox.view and automation.view (its screens read their rows;
  /// the server refuses it otherwise with `growth_needs_inbox_automation`).
  reportsGrowth('reports.growth'),

  /// The inbox (specs/016): see conversations, reply to them, and manage tags.
  inboxView('inbox.view'),
  inboxReply('inbox.reply'),
  tagsManage('tags.manage'),

  /// Automation (specs/017): see flows, rules and their numbers; edit, activate, submit templates, apply presets.
  automationView('automation.view'),
  automationManage('automation.manage'),

  /// The clinic's website (specs/024): see the sites and pages, edit them, and publish them.
  sitesView('sites.view'),
  sitesEdit('sites.edit'),
  sitesPublish('sites.publish'),
  sitesCustomCode('sites.custom_code'),
  adminApproveRequests('admin.approve_requests'),
  adminViewAuditLog('admin.view_audit_log');

  const Permission(this.value);

  final String value;

  /// Permissions that change data. While the licence is read-only none of them is granted in the
  /// app (the database also refuses the write). Viewing, clinic settings, device registration,
  /// removing a PC (a stolen PC must be cut off whatever the licence), sync discard and the audit log
  /// are not in it.
  static const Set<Permission> writes = <Permission>{
    patientsCreate,
    patientsEdit,
    patientsMerge,
    billingPriceEdit,
    expensesCategories,
    rolesEdit,
    catalogManage,
    doctorsManage,
    appointmentsManage,
    doctorsAbsence,
    appointmentsOverbook,
    bookingSettings,
    bookingOnlineSettings,
    roomUse,
    queueManage,
    ttsWords,
    visitsRecord,
    visitsRecordPast,
    billingCollect,
    billingIssue,
    billingVoid,
    billingRefund,
    billingReview,
    cashManage,
    expensesRecord,
    expensesManage,
    doctorsPay,
    doctorsPayOrders,
    cashCashIn,
    inboxReply,
    tagsManage,
    automationManage,
    sitesEdit,
    sitesPublish,
    sitesCustomCode,
    staffManage,
    tasksManage,
    adminApproveRequests,
  };

  /// Null for a key this version of the app does not know: no permission.
  static Permission? fromValue(String? value) {
    for (final Permission p in Permission.values) {
      if (p.value == value) {
        return p;
      }
    }
    return null;
  }
}
