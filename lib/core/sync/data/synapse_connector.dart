import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:powersync/powersync.dart';
import 'package:synapse/core/db/cols/ad_cols.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/cols/doctor_pay_cols.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/db/cols/growth_cols.dart';
import 'package:synapse/core/db/cols/growth_report_cols.dart';
import 'package:synapse/core/db/request_hold.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/sync/data/issue_replayer.dart';
import 'package:synapse/core/sync/data/server_time_service.dart';
import 'package:synapse/core/sync/data/sync_credentials.dart';
import 'package:synapse/core/sync/data/sync_issues_store.dart';
import 'package:synapse/core/sync/data/upload_classifier.dart';
import 'package:synapse/core/sync/data/upload_remote.dart';
import 'package:synapse/core/utils/app_logger.dart';

/// Connects the local database to the clinic's server (specs/002 research R6, R9).
///
/// - **Download** uses the access token of the member who is working (or the last one, or any
///   other signed in on this PC); every member of a clinic receives the same data, so the choice
///   never changes what is downloaded.
/// - **Upload** takes the next local transaction, finds the member who made it from the
///   `_metadata` stamped on each write, and sends it with that member's own session. The server
///   takes the actor from that session. A change the server refuses, or whose member has no
///   session, is parked in "Needs attention" and the queue moves on, so one member's problem
///   never blocks anybody else's changes (FR-025).
class SynapseConnector extends PowerSyncBackendConnector implements IssueReplayer {
  SynapseConnector({
    required this.credentials,
    required this.remote,
    required this.issues,
    required this.serverTime,
    required this.hasSession,
    this.canWrite = _always,
    this.onSessionMissing,
    this.carrierFor,
    this.noteCarrierFor,
    this.uploadsPaused = _never,
    this.onVersionRefused,
  });

  static bool _never() => false;

  /// True while this build is locked by the version gate: nothing is sent and nothing is parked, the queue waits
  /// whole for the updated build (it opens the same database and sends it).
  final bool Function() uploadsPaused;

  /// Told when the server refused a change because this build is below the minimum version.
  final void Function()? onVersionRefused;

  static bool _always() => true;

  final SyncCredentials credentials;
  final UploadRemote remote;
  final SyncIssuesStore issues;
  final ServerTimeService serverTime;

  /// Whether this PC holds a saved session for the member (no network needed to answer).
  final bool Function(String memberId) hasSession;

  /// Whether the licence lets this PC write now (turns a refusal on the licence-checked tables
  /// into a "licence had ended" park).
  final bool Function() canWrite;

  /// Told when a change was set aside because its author has no saved sign-in on this PC, so the
  /// app asks that member for their password instead of letting them go on working unsaved.
  final void Function(String memberId)? onSessionMissing;

  /// Readiness D2: for an author who was turned off (so can no longer sign in), another member
  /// signed in on this PC who hands that author's waiting money rows to the server, where they are
  /// held for review instead of being booked; null when there is none.
  final Future<String?> Function(String authorId)? carrierFor;

  /// Another signed-in member of this PC who can send a security note about [authorId] (their session is the
  /// one the server records the note under, QA fix B). Unlike [carrierFor] the author may be active.
  final Future<String?> Function(String authorId)? noteCarrierFor;

  /// The money rows the server can hold for review when their author was turned off.
  static const Set<String> carriedTables = <String>{
    Tables.invoices,
    Tables.invoiceLines,
    Tables.invoiceVoids,
    Tables.payments,
    Tables.cashDays,
    Tables.cashDayClosings,
    Tables.cashTransfers,
    Tables.expenses,
    Tables.doctorMoney,
    Tables.doctorEarnings,
    Tables.cashIns,
  };

  /// Failed attempts per transaction (keyed by the first entry), for the 20-attempt rule.
  final Map<int, int> _attempts = <int, int>{};

  @override
  Future<PowerSyncCredentials?> fetchCredentials() => credentials.fetch();

  @override
  Future<void> uploadData(PowerSyncDatabase database) async {
    final CrudTransaction? tx = await database.getNextCrudTransaction();
    if (tx == null) {
      return;
    }
    await uploadTransaction(tx);
  }

  /// The entries that go to the server.
  ///
  /// - A merge writes the ledger row and both patient rows in one local transaction; the server's
  ///   `merge_contacts` does both patient updates itself, so the local patient writes of that merge
  ///   are not sent (sending them would race the server merge and the merged row would be refused as
  ///   already merged).
  /// - A booking or an arrival of a lead also turns the lead into a patient and moves its open
  ///   journey on, on this PC, so the screens follow offline (`LeadGrowth`). The server's insert
  ///   trigger on appointments and queue tickets does the same, so those two local writes are not
  ///   sent: the member who books may not hold `patients.edit`, and nothing would be gained.
  @visibleForTesting
  static List<CrudEntry> sendable(List<CrudEntry> entries) {
    final Set<String> folded = <String>{
      for (final CrudEntry e in entries)
        if (e.table == Tables.contactMerges && e.op == UpdateType.put) ...<String>{
          if (e.opData?[ContactMergesCols.survivorId] case final String id) id,
          if (e.opData?[ContactMergesCols.mergedId] case final String id) id,
        },
    };
    // A website request answered on the Desk (specs/024 FR-034a): the task closed as booked or declined is
    // sent; the server settles the hold itself, so the local echo (`RequestHold`) is not.
    final bool settles = entries.any(
      (CrudEntry e) =>
          e.table == Tables.flowTasks &&
          e.op == UpdateType.patch &&
          e.opData?[FlowTasksCols.status] == 'done' &&
          (e.opData?[FlowTasksCols.outcome] == 'booked' ||
              e.opData?[FlowTasksCols.outcome] == 'declined'),
    );
    final bool grows =
        settles ||
        entries.any(
          (CrudEntry e) =>
              e.op == UpdateType.put &&
              (e.table == Tables.appointments || e.table == Tables.queueTickets),
        );
    if (folded.isEmpty && !grows) {
      return entries;
    }
    return <CrudEntry>[
      for (final CrudEntry e in entries)
        if (!(e.table == Tables.contacts && e.op == UpdateType.patch && folded.contains(e.id)) &&
            !(grows && _isLeadGrowth(e)) &&
            !(settles && _isHoldEcho(e)))
          e,
    ];
  }

  /// The local echo of the server's hold settle: an appointment patch that only moves a request to booked or
  /// cancelled (`RequestHold.echoKeys`).
  static bool _isHoldEcho(CrudEntry e) {
    if (e.table != Tables.appointments || e.op != UpdateType.patch) {
      return false;
    }
    final Map<String, dynamic> d = e.opData ?? const <String, dynamic>{};
    final Object? status = d[AppointmentsCols.status];
    return (status == 'booked' || status == 'cancelled') &&
        d.keys.every((String k) => RequestHold.echoKeys.contains(k) || _stampKeys.contains(k));
  }

  static const Set<String> _stampKeys = <String>{'updated_at', 'updated_by', 'device_id'};

  /// The local echo of the server's `_grow_lead_to_patient` trigger: a patient patch that only
  /// sets `lifecycle = active`, or a journey patch that only moves the stage to booked or attended.
  static bool _isLeadGrowth(CrudEntry e) {
    if (e.op != UpdateType.patch) {
      return false;
    }
    final Map<String, dynamic> d = e.opData ?? const <String, dynamic>{};
    bool only(Set<String> keys) =>
        d.keys.every((String k) => keys.contains(k) || _stampKeys.contains(k));
    if (e.table == Tables.contacts) {
      return d[ContactsCols.lifecycle] == 'active' && only(const <String>{ContactsCols.lifecycle});
    }
    if (e.table == Tables.opportunities) {
      final Object? stage = d[OpportunitiesCols.stage];
      return (stage == 'booked' || stage == 'attended') &&
          only(const <String>{OpportunitiesCols.stage, OpportunitiesCols.stageAt});
    }
    return false;
  }

  /// One local transaction: send, then complete or park. Throws only to retry.
  Future<void> uploadTransaction(CrudTransaction tx) async {
    if (uploadsPaused()) {
      // Thrown before anything is sent or parked: PowerSync keeps the transaction and asks again later.
      throw const UploadsPausedException();
    }
    final List<CrudEntry> entries = tx.crud;
    if (entries.isEmpty) {
      await tx.complete();
      return;
    }
    final int key = entries.first.clientId;

    // Nothing is ever deleted by sync (patients: FR-024; history is insert-only). A delete has no
    // author stamp, so it is recognised before the author is looked up.
    if (entries.any((CrudEntry e) => e.op == UpdateType.delete)) {
      await _park(tx, entries, SyncReasons.refusedByServer, 'delete_not_allowed', null);
      return;
    }

    final _Author author = _authorOf(entries);
    if (author.memberId == null) {
      await _park(tx, entries, author.reason!, null, null);
      return;
    }
    final String memberId = author.memberId!;
    if (!hasSession(memberId)) {
      final List<CrudEntry> rest = await _carry(memberId, entries);
      if (rest.isEmpty) {
        await tx.complete();
        return;
      }
      await _park(tx, rest, SyncReasons.memberSessionMissing, null, memberId);
      onSessionMissing?.call(memberId);
      return;
    }

    String? failedTable;
    try {
      await _sendAll(memberId, sendable(entries), (String t) => failedTable = t);
      _attempts.remove(key);
      await tx.complete();
    } on Object catch (error) {
      if (UploadClassifier.isVersionRefusal(error)) {
        onVersionRefused?.call();
        rethrow;
      }
      final int attempts = (_attempts[key] ?? 0) + 1;
      _attempts[key] = attempts;
      final UploadDecision decision = UploadClassifier.classify(
        error,
        attempts: attempts,
        table: failedTable,
        canWrite: canWrite(),
      );
      // Only the decision is logged, never the error text (it can hold patient data).
      AppLogger.error(
        'upload: ${decision.action.name} ${decision.reasonCode ?? ''} ${decision.serverCode ?? ''}',
      );
      if (decision.action == UploadAction.retry) {
        rethrow;
      }
      _attempts.remove(key);
      await _park(tx, entries, decision.reasonCode!, decision.serverCode, memberId, attempts);
    }
  }

  /// "Try again" on a parked change: send it as it was made, under its author's session.
  /// Returns null when the clinic accepted it, or why not.
  @override
  Future<UploadDecision?> replay(List<CrudEntry> entries, {required int attempts}) async {
    if (uploadsPaused()) {
      return const UploadDecision.retry();
    }
    final _Author author = _authorOf(entries);
    if (author.memberId == null) {
      return UploadDecision.park(author.reason!);
    }
    if (!hasSession(author.memberId!)) {
      return const UploadDecision.park(SyncReasons.memberSessionMissing);
    }
    String? failedTable;
    try {
      await _sendAll(author.memberId!, sendable(entries), (String t) => failedTable = t);
      return null;
    } on Object catch (error) {
      AppLogger.error('retry: ${error.runtimeType}');
      return UploadClassifier.classify(
        error,
        attempts: attempts,
        table: failedTable,
        canWrite: canWrite(),
      );
    }
  }

  /// Hands the money rows of a turned-off [authorId] to the server through another member's session
  /// (readiness D2) and returns the entries left to park. Nothing is handed over when there is no
  /// carrier, and everything is parked as before when the server refuses.
  Future<List<CrudEntry>> _carry(String authorId, List<CrudEntry> entries) async {
    final List<CrudEntry> money = <CrudEntry>[
      for (final CrudEntry e in entries)
        if (e.op == UpdateType.put && carriedTables.contains(e.table)) e,
    ];
    final List<CrudEntry> notes = <CrudEntry>[
      for (final CrudEntry e in entries)
        if (e.op == UpdateType.put && e.table == Tables.securityEvents) e,
    ];
    final Set<CrudEntry> sent = <CrudEntry>{};
    if (money.isNotEmpty && carrierFor != null) {
      final String? carrier = await carrierFor!(authorId);
      if (carrier != null && carrier != authorId && hasSession(carrier)) {
        try {
          for (final CrudEntry e in money) {
            await remote.carryMoneyRow(memberId: carrier, table: e.table, row: _moneyRow(e));
          }
          sent.addAll(money);
        } on Object catch (error) {
          AppLogger.error('carry: ${error.runtimeType}');
        }
      }
    }
    if (notes.isNotEmpty && noteCarrierFor != null) {
      // A note about someone's PIN needs no review: the server records it as the carrier (the session member).
      final String? carrier = await noteCarrierFor!(authorId);
      if (carrier != null && carrier != authorId && hasSession(carrier)) {
        try {
          for (final CrudEntry e in notes) {
            await remote.recordSecurityEvent(memberId: carrier, row: _securityRow(e));
          }
          sent.addAll(notes);
        } on Object catch (error) {
          AppLogger.error('note: ${error.runtimeType}');
        }
      }
    }
    return <CrudEntry>[
      for (final CrudEntry e in entries)
        if (!sent.contains(e)) e,
    ];
  }

  Future<void> _park(
    CrudTransaction tx,
    List<CrudEntry> entries,
    String reason,
    String? serverCode,
    String? memberId, [
    int attempts = 0,
  ]) async {
    await issues.park(
      entries: entries,
      reasonCode: reason,
      serverCode: serverCode,
      memberId: memberId,
      attempts: attempts,
    );
    await tx.complete();
  }

  /// Sends [entries] in order. The earning rows of one source (a payment, refund, invoice, void
  /// or linked bill) go together in one `record_doctor_earnings` call, at the place of the first.
  Future<void> _sendAll(
    String memberId,
    List<CrudEntry> entries,
    void Function(String table) onTable,
  ) async {
    final Set<int> sent = <int>{};
    for (int i = 0; i < entries.length; i++) {
      if (sent.contains(i)) {
        continue;
      }
      final CrudEntry e = entries[i];
      onTable(e.table);
      if (e.table != Tables.doctorEarnings) {
        await _send(memberId, e);
        continue;
      }
      if (e.op != UpdateType.put) {
        // Earnings are insert-only: a correction is a new row.
        throw const ChangeNotSendable('insert_only');
      }
      final Object? source = e.opData?[DoctorEarningsCols.sourceId];
      final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[];
      for (int j = i; j < entries.length; j++) {
        final CrudEntry x = entries[j];
        if (x.table == Tables.doctorEarnings &&
            x.op == UpdateType.put &&
            x.opData?[DoctorEarningsCols.sourceId] == source) {
          rows.add(<String, dynamic>{...?x.opData, 'id': x.id});
          sent.add(j);
        }
      }
      await remote.recordDoctorEarnings(memberId: memberId, rows: rows);
    }
  }

  Future<void> _send(String memberId, CrudEntry e) async {
    switch (e.table) {
      case Tables.contacts:
        if (e.op == UpdateType.delete) {
          // Patients are never deleted by sync (FR-024); there is no delete action in the app.
          throw const ChangeNotSendable('delete_not_allowed');
        }
        final DateTime? at = await remote.mergeContact(
          memberId: memberId,
          id: e.id,
          op: e.op.toJson(),
          data: Map<String, dynamic>.of(e.opData ?? const <String, dynamic>{}),
          deviceTime: _deviceTime(e) ?? DateTime.now().toUtc(),
        );
        if (at != null) {
          await serverTime.raise(at);
        }
      case Tables.departments:
      case Tables.catalogItems:
      case Tables.itemPrices:
      case Tables.doctors:
      case Tables.doctorServices:
      case Tables.visitChargeRules:
      case Tables.spokenWords:
      case Tables.doctorSchedules:
      case Tables.doctorPeriods:
      case Tables.roomSignals:
      case Tables.doctorDayStatus:
      case Tables.doctorAbsences:
      case Tables.appointments:
      case Tables.queueTickets:
      case Tables.paymentMethods:
      case Tables.visits:
      case Tables.visitItems:
      case Tables.treatmentPlans:
      case Tables.treatmentPlanItems:
      case Tables.patientFiles:
      case Tables.cashAccounts:
      case Tables.approvals:
      case Tables.payers:
      case Tables.patientFlags:
      case Tables.contactFlags:
      case Tables.contactAlerts:
      case Tables.channelConsents:
      case Tables.taskRoutines:
      case Tables.staffTasks:
      case Tables.reminderCalls:
      case Tables.callItems:
      case Tables.moneyTasks:
      case Tables.guideMarks:
      case Tables.expenseCategories:
      case Tables.expenseTemplates:
      case Tables.vendors:
      case Tables.doctorPayPlans:
      case Tables.doctorPayRules:
      case Tables.doctorShiftsWorked:
      case Tables.doctorPayOrders:
      case Tables.tags:
      case Tables.opportunities:
      case Tables.engagementSettings:
      case Tables.conversations:
      case Tables.channelConnections:
      case Tables.messagingSettings:
      case Tables.messageTemplates:
      case Tables.flows:
      case Tables.flowVersions:
      case Tables.flowSteps:
      case Tables.rules:
      case Tables.flowTasks:
        // Growth tables (specs/016): merge_row takes only the columns the contract lets devices write
        // (conversations: unread_count; channel connections: their two limits). Engine tables (specs/017):
        // automation.manage; a flow task only its outcome (inbox.reply). A flow or rule set active is checked by the
        // server when it arrives; a refusal comes back as activation_problem on the row.
        if (e.op == UpdateType.delete) {
          // Catalog and doctor rows are never removed by sync; "turn off" is a mark.
          throw const ChangeNotSendable('delete_not_allowed');
        }
        final DateTime? at = await remote.mergeRow(
          memberId: memberId,
          table: e.table,
          id: e.id,
          op: e.op.toJson(),
          data: _growthColumns(e, _mergeData(e)),
          deviceTime: _deviceTime(e) ?? DateTime.now().toUtc(),
        );
        if (at != null) {
          await serverTime.raise(at);
        }
      case Tables.contactMerges:
        if (e.op != UpdateType.put) {
          // A merge is a ledger entry: it is sent once and never changed.
          throw const ChangeNotSendable('insert_only');
        }
        final Map<String, dynamic> row = <String, dynamic>{...?e.opData};
        Map<String, dynamic> choices = <String, dynamic>{};
        final Object? raw = row['choices'];
        if (raw is String && raw.isNotEmpty) {
          try {
            final Object? decoded = jsonDecode(raw);
            if (decoded is Map<String, dynamic>) choices = decoded;
          } on FormatException {
            // sent empty: the survivor keeps its own values
          }
        }
        await remote.mergeContacts(
          memberId: memberId,
          id: e.id,
          survivorId: row['survivor_id'] as String? ?? '',
          mergedId: row['merged_id'] as String? ?? '',
          choices: choices,
          reason: row['reason'] as String? ?? '',
          deviceTime: _deviceTime(e) ?? DateTime.now().toUtc(),
        );
      case Tables.leadLinks:
        if (e.op != UpdateType.put) {
          // A link is said once; nothing else is ever sent for it.
          throw const ChangeNotSendable('insert_only');
        }
        await remote.linkLead(
          memberId: memberId,
          leadId: e.opData?[LeadLinksCols.leadId] as String? ?? '',
          patientId: e.opData?[LeadLinksCols.patientId] as String? ?? '',
        );
      case Tables.consentChanges:
      case Tables.events:
      case Tables.auditLog:
      case Tables.priceChanges:
      case Tables.queueMoves:
      case Tables.absenceDecisions:
      case Tables.cashIns:
      case Tables.cashInConfirms:
      case Tables.expenseAttachments:
        if (e.op != UpdateType.put) {
          // History is insert-only: nothing else is ever sent for it.
          throw const ChangeNotSendable('insert_only');
        }
        await remote.insertIgnoringDuplicates(
          memberId: memberId,
          table: e.table,
          row: _jsonColumns(e),
        );
      case Tables.securityEvents:
        if (e.op != UpdateType.put) {
          throw const ChangeNotSendable('insert_only');
        }
        await remote.recordSecurityEvent(memberId: memberId, row: _securityRow(e));
      case Tables.invoices:
      case Tables.invoiceLines:
      case Tables.invoiceVoids:
      case Tables.payments:
      case Tables.cashDays:
      case Tables.cashDayClosings:
      case Tables.cashTransfers:
        if (e.op != UpdateType.put) {
          // Money is insert-only: nothing else is ever sent for it.
          throw const ChangeNotSendable('insert_only');
        }
        await remote.recordMoney(memberId: memberId, table: e.table, row: _moneyRow(e));
      case Tables.expenses:
        if (e.op != UpdateType.put) {
          // An expense is insert-only: a mistake is a reversing row (specs/014).
          throw const ChangeNotSendable('insert_only');
        }
        await remote.recordExpense(memberId: memberId, row: _moneyRow(e));
      case Tables.vendorBills:
        if (e.op != UpdateType.put) {
          // A vendor's bill is insert-only: a mistake is a reversing row.
          throw const ChangeNotSendable('insert_only');
        }
        await remote.recordVendorBill(memberId: memberId, row: _moneyRow(e));
      case Tables.paymentSchedules:
        if (e.op == UpdateType.delete) {
          // An agreement is cancelled (status), never removed.
          throw const ChangeNotSendable('delete_not_allowed');
        }
        await remote.savePaymentSchedule(memberId: memberId, row: _moneyRow(e));
      case Tables.doctorMoney:
        if (e.op != UpdateType.put) {
          // A payout, advance or adjustment is insert-only: a mistake is a reversing row.
          throw const ChangeNotSendable('insert_only');
        }
        await remote.recordDoctorMoney(memberId: memberId, row: _moneyRow(e));
      case Tables.contactTags:
        // One active row per person and tag, with the same id on the PC and the server.
        final Map<String, dynamic> row = <String, dynamic>{...?e.opData};
        if (e.op == UpdateType.delete) {
          await remote.untagContactRow(memberId: memberId, id: e.id);
        } else {
          final String? contactId = row['contact_id'] as String?;
          final String? tagId = row['tag_id'] as String?;
          if (contactId == null || tagId == null) {
            // A patch of an existing row (a new end date) carries no person; it is sent again as
            // the whole row by the next put, so it is refused here.
            throw const ChangeNotSendable('invalid_value');
          }
          await remote.tagContact(
            memberId: memberId,
            contactId: contactId,
            tagId: tagId,
            expiresAt: row['expires_at'] as String?,
          );
        }
      case Tables.messages:
        // Only manual messages leave the PC this way; WhatsApp API messages go through wa-send online.
        final Map<String, dynamic> row = <String, dynamic>{...?e.opData};
        if (e.op == UpdateType.put) {
          if (row['sent_via'] != 'manual' || row['contact_id'] == null) {
            throw const ChangeNotSendable('server_only');
          }
          await remote.recordManualMessage(
            memberId: memberId,
            id: e.id,
            contactId: row['contact_id'] as String,
            text: row['body'] as String? ?? '',
          );
        } else if (e.op == UpdateType.patch) {
          final Object? state = row['state'];
          if (state == 'manual_sent') {
            await remote.markManualMessage(memberId: memberId, id: e.id, outcome: 'sent');
          } else if (state == 'failed' && row['failure_code'] == 'manual_no_whatsapp') {
            await remote.markManualMessage(memberId: memberId, id: e.id, outcome: 'no_whatsapp');
          } else if (state == 'failed' && row['failure_code'] == 'manual_not_sent') {
            // "Couldn't send": the message is closed, the number's WhatsApp state is not touched.
            await remote.markManualMessage(memberId: memberId, id: e.id, outcome: 'not_sent');
          } else {
            throw const ChangeNotSendable('server_only');
          }
        } else {
          throw const ChangeNotSendable('delete_not_allowed');
        }
      case Tables.adSettings:
        await _sendAdSettings(memberId, e);
      case Tables.growthAlerts:
      case Tables.growthSuggestionMarks:
        await _sendGrowth(memberId, e);
      case Tables.growthSettings:
      case Tables.growthMonths:
      case Tables.growthWeeklyReports:
      case Tables.adAccounts:
      case Tables.adObjects:
      case Tables.adSpendDays:
      case Tables.adFxRates:
      case Tables.channelIdentities:
      case Tables.adTouches:
      case Tables.appConfig:
      case Tables.reviewFlags:
      case Tables.flowRuns:
      case Tables.flowStepStats:
      case Tables.priceTable:
      case Tables.presets:
        // Made on the server; the PC never sends it.
        throw const ChangeNotSendable('server_only');
      default:
        throw const ChangeNotSendable('unknown_table');
    }
  }

  /// The only ad column a PC writes (specs/018): the owner's "send outcomes to Meta" switch, through merge_row
  /// (which checks reports.money_ads and records who and when). Anything else of the row is the server's.
  Future<void> _sendAdSettings(String memberId, CrudEntry e) async {
    final Map<String, dynamic> data = _mergeData(e);
    final bool onlySwitch =
        data.containsKey(AdSettingsCols.sendOutcomes) &&
        data.keys.every(_adSettingsWritable.contains);
    if (e.op != UpdateType.patch || !onlySwitch) {
      throw const ChangeNotSendable('server_only');
    }
    final DateTime? at = await remote.mergeRow(
      memberId: memberId,
      table: e.table,
      id: e.id,
      op: e.op.toJson(),
      data: data,
      deviceTime: _deviceTime(e) ?? DateTime.now().toUtc(),
    );
    if (at != null) {
      await serverTime.raise(at);
    }
  }

  /// The two Growth rows a PC writes (specs/019): hiding an alert (its audience's permission) and marking a
  /// suggestion (insert only). Everything else of the Growth tables is the server's.
  Future<void> _sendGrowth(String memberId, CrudEntry e) async {
    final Map<String, dynamic> data = _mergeData(e)
      ..removeWhere((String _, dynamic v) => v == null);
    final bool ok = e.table == Tables.growthAlerts
        ? e.op == UpdateType.patch &&
              e.opData?.containsKey(GrowthAlertsCols.hiddenUntil) == true &&
              data.keys.every(_growthAlertWritable.contains)
        : e.op == UpdateType.put && data.keys.every(_growthMarkWritable.contains);
    if (!ok) {
      throw const ChangeNotSendable('server_only');
    }
    if (e.table == Tables.growthAlerts && !data.containsKey(GrowthAlertsCols.hiddenUntil)) {
      // "Show again": the hide is cleared.
      data[GrowthAlertsCols.hiddenUntil] = null;
    }
    final DateTime? at = await remote.mergeRow(
      memberId: memberId,
      table: e.table,
      id: e.id,
      op: e.op.toJson(),
      data: data,
      deviceTime: _deviceTime(e) ?? DateTime.now().toUtc(),
    );
    if (at != null) {
      await serverTime.raise(at);
    }
  }

  static const Set<String> _growthAlertWritable = <String>{
    GrowthAlertsCols.hiddenUntil,
    GrowthAlertsCols.hiddenBy,
    CommonCols.updatedAt,
    CommonCols.updatedBy,
    CommonCols.deviceId,
  };

  static const Set<String> _growthMarkWritable = <String>{
    CommonCols.orgId,
    GrowthSuggestionMarksCols.ruleKey,
    GrowthSuggestionMarksCols.subjectKey,
    GrowthSuggestionMarksCols.mark,
    GrowthSuggestionMarksCols.until,
    CommonCols.createdAt,
    CommonCols.createdBy,
    CommonCols.updatedAt,
    CommonCols.updatedBy,
    CommonCols.deviceId,
  };

  /// The Growth columns of rows that already go up through merge_row (specs/019): a flow's report group goes up
  /// only when it has a value (who and when are the server's), and a call task made from a suggestion goes up as
  /// exactly the columns of merge_row's suggestion-task route (a new row with no run, send or outcome).
  static Map<String, dynamic> _growthColumns(CrudEntry e, Map<String, dynamic> data) {
    if (e.table == Tables.flows) {
      data
        ..remove(FlowsCols.reportGroupBy)
        ..remove(FlowsCols.reportGroupAt);
      if (data[FlowsCols.reportGroup] == null) {
        data.remove(FlowsCols.reportGroup);
      }
    } else if (e.table == Tables.flowTasks) {
      if (data[FlowTasksCols.suggestionKey] == null) {
        data.remove(FlowTasksCols.suggestionKey);
      } else if (e.op == UpdateType.put) {
        data.removeWhere((String k, dynamic v) => v == null || !_suggestionTaskColumns.contains(k));
      }
    }
    return data;
  }

  static const Set<String> _suggestionTaskColumns = <String>{
    CommonCols.orgId,
    FlowTasksCols.suggestionKey,
    FlowTasksCols.contactId,
    FlowTasksCols.kind,
    FlowTasksCols.titleEn,
    FlowTasksCols.titleAr,
    FlowTasksCols.note,
    FlowTasksCols.roleId,
    FlowTasksCols.dueAt,
    FlowTasksCols.status,
    CommonCols.createdAt,
    CommonCols.createdBy,
    CommonCols.updatedAt,
    CommonCols.updatedBy,
    CommonCols.deviceId,
  };

  static const Set<String> _adSettingsWritable = <String>{
    AdSettingsCols.sendOutcomes,
    CommonCols.updatedAt,
    CommonCols.updatedBy,
    CommonCols.deviceId,
  };

  /// Columns the server reads as JSON objects or arrays, and as booleans: the app keeps the first
  /// as text and the second as 0/1.
  static const Set<String> _jsonObjectColumns = <String>{
    'name_i18n',
    'branch_ids',
    'follow_up',
    'weekdays',
    'plan',
    'buttons',
    'variable_fallbacks',
    'goal_conditions',
    'condition',
    'conditions',
    'actions',
  };
  static const Set<String> _booleanColumns = <String>{
    'is_active',
    'needs_reference',
    'offers_all_of_specialty',
    'allow_over',
    'urgent',
    'booked_on_time',
    'pinned',
    'desk',
    'deduct_external',
    'show_statement',
    'reply_stops',
    'engine_paused',
    'send_outcomes',
    'ai_rating',
  };

  /// The data `merge_row` receives: JSON columns decoded, booleans sent as true/false. A value that
  /// cannot be read is sent as it is, so the server refuses it with its own check.
  static Map<String, dynamic> _mergeData(CrudEntry e) {
    final Map<String, dynamic> data = Map<String, dynamic>.of(
      e.opData ?? const <String, dynamic>{},
    );
    for (final String k in _jsonObjectColumns) {
      final Object? raw = data[k];
      if (raw is String) {
        try {
          data[k] = jsonDecode(raw);
        } on FormatException {
          // sent as text: the server's check refuses it
        }
      }
    }
    for (final String k in _booleanColumns) {
      final Object? raw = data[k];
      if (raw is num) {
        data[k] = raw != 0;
      } else if (raw is String) {
        data[k] = raw == '1' || raw == 'true';
      }
    }
    return data;
  }

  /// The money row `record_money` receives: JSON columns decoded and booleans sent as true/false.
  static Map<String, dynamic> _moneyRow(CrudEntry e) {
    final Map<String, dynamic> row = <String, dynamic>{...?e.opData, 'id': e.id};
    for (final String k in _moneyJsonColumns) {
      final Object? raw = row[k];
      if (raw is String && raw.isNotEmpty) {
        try {
          row[k] = jsonDecode(raw);
        } on FormatException {
          // sent as text: the server refuses it as a bad row
        }
      }
    }
    for (final String k in _moneyBooleanColumns) {
      final Object? raw = row[k];
      if (raw is num) {
        row[k] = raw != 0;
      }
    }
    return row;
  }

  static const Set<String> _moneyJsonColumns = <String>{
    'count_details',
    'method_totals',
    'instalments',
  };
  static const Set<String> _moneyBooleanColumns = <String>{
    'auto_opened',
    'closed_elsewhere',
    'pays_vendor',
  };

  /// The row to insert. The app stores JSON columns as text; the server wants real JSON.
  /// A security note as the server's `record_security_event` takes it: its details as an object. The author stamp
  /// on the row is ignored there (the server uses the session's member).
  static Map<String, dynamic> _securityRow(CrudEntry e) {
    final Map<String, dynamic> row = <String, dynamic>{...?e.opData, 'id': e.id};
    final Object? raw = row['details'];
    if (raw is String && raw.isNotEmpty) {
      try {
        row['details'] = jsonDecode(raw);
      } on FormatException {
        row['details'] = <String, dynamic>{};
      }
    }
    return row;
  }

  static Map<String, dynamic> _jsonColumns(CrudEntry e) {
    final Map<String, dynamic> row = <String, dynamic>{...?e.opData, 'id': e.id};
    final String column = e.table == Tables.events ? 'data' : 'diff';
    final Object? raw = row[column];
    if (raw is String && raw.isNotEmpty) {
      try {
        row[column] = jsonDecode(raw);
      } on FormatException {
        row[column] = <String, dynamic>{};
      }
    }
    // A queue step keeps what the ticket was before it (an object; the server checks it).
    final Object? snap = row['snapshot'];
    if (snap is String && snap.isNotEmpty) {
      try {
        row['snapshot'] = jsonDecode(snap);
      } on FormatException {
        row['snapshot'] = null;
      }
    }
    return row;
  }

  static _Author _authorOf(List<CrudEntry> entries) {
    String? member;
    for (final CrudEntry e in entries) {
      // PowerSync does not keep `_metadata` on insert-only tables (audit_log), so their author is
      // read from the stamp every row carries. Without this every change with an audit row was
      // parked as "member session missing" and never reached the clinic.
      final String? m = (_metadata(e)?['m'] as String?) ?? _stampedBy(e);
      if (m == null || m.isEmpty) {
        return const _Author.missing();
      }
      if (member != null && member != m) {
        // One local transaction is written by one member; anything else is not sent.
        return const _Author.confused();
      }
      member = m;
    }
    return _Author(member);
  }

  static String? _stampedBy(CrudEntry e) {
    final Object? by = e.opData?['created_by'] ?? e.opData?['updated_by'];
    return by is String && by.isNotEmpty ? by : null;
  }

  static Map<String, dynamic>? _metadata(CrudEntry e) {
    final String? raw = e.metadata;
    if (raw == null) {
      return null;
    }
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } on Object {
      return null;
    }
  }

  static DateTime? _deviceTime(CrudEntry e) {
    final String? t = _metadata(e)?['t'] as String?;
    return t == null ? null : DateTime.tryParse(t);
  }
}

class _Author {
  const _Author(this.memberId) : reason = null;

  const _Author.missing() : memberId = null, reason = SyncReasons.memberSessionMissing;

  const _Author.confused() : memberId = null, reason = SyncReasons.couldNotSend;

  final String? memberId;
  final String? reason;
}

/// The version gate holds uploads back (this build is below the minimum): the queue is kept as it is.
class UploadsPausedException implements Exception {
  const UploadsPausedException();
}
