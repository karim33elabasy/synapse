/// Permission keys checked in this slice. Stored as data in `roles.permissions`.
enum Permission {
  patientsView('patients.view'),
  patientsCreate('patients.create'),
  patientsEdit('patients.edit'),
  patientsAlertsView('patients.alerts.view'),
  patientsMerge('patients.merge'),
  devicesRegister('devices.register'),
  staffManage('staff.manage'),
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
  roomUse('room.use'),
  queueManage('queue.manage'),
  visitsRecord('visits.record'),
  billingCollect('billing.collect'),
  billingVoid('billing.void'),
  billingRefund('billing.refund'),
  billingReview('billing.review'),
  cashManage('cash.manage'),
  cashOversee('cash.oversee'),
  expensesRecord('expenses.record'),
  expensesManage('expenses.manage'),

  /// Pay a doctor within the balance (specs/015).
  doctorsPay('doctors.pay'),

  /// The Reports tab and the day's summary (specs/015).
  reportsView('reports.view'),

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
  adminApproveRequests('admin.approve_requests'),
  adminViewAuditLog('admin.view_audit_log');

  const Permission(this.value);

  final String value;

  /// Permissions that change data. While the licence is read-only none of them is granted in the
  /// app (the database also refuses the write). Viewing, clinic settings, device registration,
  /// sync discard and the audit log are not in it.
  static const Set<Permission> writes = <Permission>{
    patientsCreate,
    patientsEdit,
    catalogManage,
    doctorsManage,
    appointmentsManage,
    doctorsAbsence,
    appointmentsOverbook,
    bookingSettings,
    roomUse,
    queueManage,
    visitsRecord,
    billingCollect,
    billingVoid,
    billingRefund,
    billingReview,
    cashManage,
    expensesRecord,
    expensesManage,
    doctorsPay,
    inboxReply,
    tagsManage,
    automationManage,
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
