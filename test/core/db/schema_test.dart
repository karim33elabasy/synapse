import 'package:flutter_test/flutter_test.dart';
import 'package:powersync/powersync.dart';
import 'package:synapse/core/db/schema.dart';
import 'package:synapse/core/db/tables.dart';

Table _t(String name) => appSchema.tables.firstWhere((Table t) => t.name == name);

void main() {
  test('every table of the slice 002 and 003 data models is declared', () {
    final Set<String> names = appSchema.tables.map((Table t) => t.name).toSet();
    expect(names, <String>{
      Tables.contacts,
      Tables.events,
      Tables.auditLog,
      Tables.securityEvents,
      Tables.organizations,
      Tables.branches,
      Tables.roles,
      Tables.members,
      Tables.devices,
      Tables.localCounters,
      Tables.deviceSettings,
      Tables.memberSessions,
      Tables.deviceRegistration,
      Tables.syncIssues,
      Tables.departments,
      Tables.catalogItems,
      Tables.itemPrices,
      Tables.priceChanges,
      Tables.doctors,
      Tables.doctorServices,
      Tables.visitChargeRules,
      Tables.spokenWords,
      Tables.doctorSchedules,
      Tables.doctorPeriods,
      Tables.bookingPolicySettings,
      Tables.roomSignals,
      Tables.doctorDayStatus,
      Tables.doctorAbsences,
      Tables.absenceDecisions,
      Tables.bookingConflicts,
      Tables.appointments,
      Tables.queueTickets,
      Tables.queueMoves,
      Tables.paymentMethods,
      Tables.visits,
      Tables.visitItems,
      Tables.invoices,
      Tables.invoiceLines,
      Tables.invoiceVoids,
      Tables.payments,
      Tables.reviewFlags,
      Tables.cashAccounts,
      Tables.cashDays,
      Tables.cashDayClosings,
      Tables.cashTransfers,
      Tables.approvals,
      Tables.approvalPinAttempts,
      Tables.guidedSteps,
      Tables.subscriptions,
      Tables.platformSettings,
      Tables.contactAlerts,
      Tables.payers,
      Tables.patientFlags,
      Tables.contactFlags,
      Tables.channelConsents,
      Tables.phoneOwners,
      Tables.vendors,
      Tables.vendorBills,
      Tables.paymentSchedules,
      Tables.treatmentPlans,
      Tables.treatmentPlanItems,
      Tables.patientFiles,
      Tables.consentChanges,
      Tables.contactMerges,
      Tables.taskRoutines,
      Tables.staffTasks,
      Tables.reminderCalls,
      Tables.callItems,
      Tables.moneyTasks,
      Tables.guideMarks,
      Tables.expenseCategories,
      Tables.expenseTemplates,
      Tables.expenses,
      Tables.uploadQueue,
      Tables.doctorPayPlans,
      Tables.doctorPayRules,
      Tables.doctorShiftsWorked,
      Tables.doctorEarnings,
      Tables.doctorMoney,
      Tables.doctorPayOrders,
      Tables.cashIns,
      Tables.cashInConfirms,
      Tables.expenseAttachments,
      Tables.channelConnections,
      Tables.channelIdentities,
      Tables.adTouches,
      Tables.conversations,
      Tables.messages,
      Tables.opportunities,
      Tables.leadLinks,
      Tables.tags,
      Tables.contactTags,
      Tables.engagementSettings,
      Tables.appConfig,
      Tables.inboxAlertMarks,
      Tables.messagingSettings,
      Tables.messageTemplates,
      Tables.flows,
      Tables.flowVersions,
      Tables.flowSteps,
      Tables.rules,
      Tables.flowTasks,
      Tables.flowRuns,
      Tables.flowStepStats,
      Tables.priceTable,
      Tables.presets,
      Tables.adSettings,
      Tables.adAccounts,
      Tables.adObjects,
      Tables.adSpendDays,
      Tables.adFxRates,
      Tables.growthSettings,
      Tables.growthMonths,
      Tables.growthAlerts,
      Tables.growthSuggestionMarks,
      Tables.growthWeeklyReports,
    });
  });

  test('slice 003 tables track metadata and never carry field_times to the PC', () {
    for (final String name in <String>[
      Tables.departments,
      Tables.catalogItems,
      Tables.itemPrices,
      Tables.priceChanges,
      Tables.doctors,
      Tables.doctorServices,
      Tables.visitChargeRules,
      Tables.doctorSchedules,
      Tables.doctorPeriods,
      Tables.appointments,
      Tables.queueTickets,
      Tables.queueMoves,
    ]) {
      expect(_t(name).trackMetadata, isTrue, reason: name);
      expect(
        _t(name).columns.map((Column c) => c.name),
        isNot(contains('field_times')),
        reason: name,
      );
    }
    expect(_t(Tables.priceChanges).insertOnly, isFalse, reason: 'history is synced both ways');
  });

  test('tables the PC writes and uploads track metadata; audit_log is readable since 007', () {
    expect(_t(Tables.contacts).trackMetadata, isTrue);
    expect(_t(Tables.events).trackMetadata, isTrue);
    expect(_t(Tables.auditLog).trackMetadata, isTrue);
    // A plain table so downloaded rows can be read; the connector still uploads inserts only.
    expect(_t(Tables.auditLog).insertOnly, isFalse);
    expect(_t(Tables.contacts).insertOnly, isFalse);
  });

  test('server arrival time is stored on synced patient tables', () {
    for (final String name in <String>[Tables.contacts, Tables.events]) {
      expect(_t(name).columns.map((Column c) => c.name), contains('server_received_at'));
    }
  });

  test('device-only tables never sync', () {
    for (final String name in <String>[
      Tables.localCounters,
      Tables.deviceSettings,
      Tables.memberSessions,
      Tables.deviceRegistration,
      Tables.syncIssues,
      Tables.guidedSteps,
      Tables.approvalPinAttempts,
      Tables.uploadQueue,
      Tables.inboxAlertMarks,
    ]) {
      expect(_t(name).localOnly, isTrue, reason: name);
    }
  });

  test('members carries what unlock needs and no secret: never the PIN hash (review D item 9)', () {
    final List<String> cols = _t(Tables.members).columns.map((Column c) => c.name).toList();
    expect(
      cols,
      containsAll(<String>['pin_set_at', 'is_active', 'must_change_password', 'sign_in_name']),
    );
    expect(cols, isNot(contains('user_id')));
    expect(cols, isNot(contains('pin_hash')));
    final List<String> own = _t(Tables.memberSessions).columns.map((Column c) => c.name).toList();
    expect(own, containsAll(<String>['pin_hash', 'pin_set_at']));
  });

  test('approvals syncs and tracks metadata; audit_log and roles gain what 007 reads', () {
    final List<String> cols = _t(Tables.approvals).columns.map((Column c) => c.name).toList();
    expect(
      cols,
      containsAll(<String>[
        'kind',
        'entity_id',
        'status',
        'requested_by',
        'decided_by',
        'expires_on',
        'pct',
      ]),
    );
    expect(_t(Tables.approvals).localOnly, isFalse);
    expect(_t(Tables.approvals).trackMetadata, isTrue);
    expect(Tables.withMetadata, contains(Tables.approvals));
    expect(
      _t(Tables.roles).columns.map((Column c) => c.name),
      containsAll(<String>['copied_from', 'deleted_at']),
    );
  });

  test('slice 010 tables and columns are present; doctor_booking_settings is gone', () {
    final Set<String> names = appSchema.tables.map((Table t) => t.name).toSet();
    expect(names, isNot(contains('doctor_booking_settings')));
    expect(
      names,
      containsAll(<String>['booking_policy_settings', 'room_signals', 'booking_conflicts']),
    );
    expect(_t(Tables.roomSignals).trackMetadata, isTrue);
    expect(Tables.withMetadata, contains(Tables.roomSignals));
    expect(Tables.withMetadata, isNot(contains(Tables.bookingConflicts)));
    expect(Tables.withMetadata, isNot(contains(Tables.bookingPolicySettings)));
    expect(
      _t(Tables.appointments).columns.map((Column c) => c.name),
      containsAll(<String>[
        'booking_mode',
        'period_id',
        'booking_no',
        'policy_snapshot',
        'is_extra',
      ]),
    );
    expect(
      _t(Tables.queueTickets).columns.map((Column c) => c.name),
      containsAll(<String>['late_reason', 'booking_no']),
    );
    expect(_t(Tables.members).columns.map((Column c) => c.name), contains('doctor_id'));
    expect(_t(Tables.contacts).columns.map((Column c) => c.name), contains('needs_completion'));
  });

  test(
    'the period indexes the Growth dashboard and the ad report cut by are declared (specs/019 R24)',
    () {
      Set<String> indexes(String table) => _t(table).indexes.map((Index i) => i.name).toSet();
      expect(indexes(Tables.adTouches), contains('ad_touches_touched'));
      expect(indexes(Tables.contacts), contains('contacts_created'));
      expect(indexes(Tables.appointments), contains('appointments_created'));
      expect(indexes(Tables.queueTickets), contains('queue_tickets_arrived'));
      expect(indexes(Tables.payments), contains('payments_paid_at'));
    },
  );
}
