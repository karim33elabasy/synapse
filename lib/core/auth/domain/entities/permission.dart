/// Permission keys checked in this slice. Stored as data in `roles.permissions`.
enum Permission {
  patientsView('patients.view'),
  patientsCreate('patients.create'),
  patientsEdit('patients.edit'),
  devicesRegister('devices.register'),
  staffManage('staff.manage'),
  settingsClinic('settings.clinic'),
  syncDiscard('sync.discard'),
  catalogManage('catalog.manage'),
  doctorsManage('doctors.manage'),
  appointmentsManage('appointments.manage'),
  queueManage('queue.manage'),
  visitsRecord('visits.record'),
  billingCollect('billing.collect'),
  billingVoid('billing.void'),
  billingRefund('billing.refund'),
  billingReview('billing.review'),
  cashManage('cash.manage'),
  cashOversee('cash.oversee'),
  adminApproveRequests('admin.approve_requests'),
  adminViewAuditLog('admin.view_audit_log');

  const Permission(this.value);

  final String value;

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
