import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthException, AuthRetryableFetchException, PostgrestException;
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/safe_code.dart';

/// Why a change was parked in "Needs attention" (one translation key each, in `SyncStrings`).
abstract class SyncReasons {
  /// The member's session on this PC ended (account disabled, session revoked).
  static const String memberSessionEnded = 'member_session_ended';

  /// There is no saved session for the member who made the change.
  static const String memberSessionMissing = 'member_session_missing';

  /// The server answered "no" (row security, a constraint, a rule in a function).
  static const String refusedByServer = 'refused_by_server';

  /// Something unknown kept failing: parked after [UploadClassifier.maxAttempts] tries.
  static const String couldNotSend = 'could_not_send';

  /// The clinic's rules do not let this member make this change (slice 003 `merge_row`).
  static const String notAllowed = 'not_allowed';

  /// The clinic refused a value (a check on the server, Postgres 23514).
  static const String invalidValue = 'invalid_value';

  /// Roles change only through the role functions, not through a plain upload (slice 007).
  static const String useRpc = 'use_rpc';

  /// An approval changed in a way the rules do not allow, for example deciding one twice.
  static const String badTransition = 'bad_transition';

  /// The person who decided an approval may not decide it (role, limit, branch, own request).
  static const String approvalNotAllowed = 'approval_not_allowed';

  /// The clinic's approval policy does not allow a decision made this way (PIN or remote).
  static const String approvalMode = 'approval_mode';

  /// The clinic's licence had ended when the change reached the server (slice 008). The change
  /// is kept; it can be sent again once the licence is renewed.
  static const String licenceEnded = 'licence_ended';

  /// The patient was merged into another record (slice 009, P0009).
  static const String contactMerged = 'contact_merged';

  /// Pregnancy was set on a patient who is not female (slice 009, P0011).
  static const String pregnancyNeedsFemale = 'pregnancy_needs_female';

  /// A merge was refused because a queue ticket is still open (slice 009, P0012).
  static const String mergeTicketOpen = 'merge_ticket_open';

  /// Slice 010 booking rules refused by `merge_row`.
  static const String notYourRoom = 'not_your_room';
  static const String bookingForbidden = 'booking_forbidden';
  static const String overbookForbidden = 'overbook_forbidden';
  static const String overbookOff = 'overbook_off';
  static const String immutableField = 'immutable_field';

  /// The row had already moved on (for example a ticket already done): shown as "Already changed".
  static const String staleTransition = 'stale_transition';

  /// A booking ahead for a doctor who sees patients only in order of arrival.
  static const String walkInOnly = 'walk_in_only';

  /// A new booking for a doctor whose day reception closed, or who is not available (specs/011).
  static const String doctorDayClosed = 'doctor_day_closed';

  /// A new booking over the doctor's maximum for the day (specs/011).
  static const String doctorDayFull = 'doctor_day_full';

  /// A new booking after the time the doctor leaves today (specs/011).
  static const String doctorLeavesEarly = 'doctor_leaves_early';

  /// A new booking inside a doctor's absence (specs/011 US1).
  static const String doctorAway = 'doctor_away';

  /// A new booking before a late doctor's new start (specs/011).
  static const String doctorStartsLate = 'doctor_starts_late';

  /// An absence for a branch the writer cannot reach, starting in the past, with its dates in the
  /// wrong order, over 90 days or with a wrong part of a day (specs/011 US1).
  static const String absenceRefused = 'absence_refused';

  /// A booked patient marked Arrived for a doctor whose bookings were closed, when the clinic's
  /// rule takes no new arrivals then (`finish_waiting` or `stop`).
  static const String arrivalsStopped = 'arrivals_stopped';

  /// A task or routine for a branch the writer has no access to.
  static const String branchNotAllowed = 'branch_not_allowed';

  /// A task given to a member (or a role) who does not work at the task's branch.
  static const String assigneeNotInBranch = 'assignee_not_in_branch';
}

/// The app itself refuses to send a change (a delete of a patient, an update of insert-only
/// history). It is parked like a refusal from the server.
class ChangeNotSendable implements Exception {
  const ChangeNotSendable(this.code);

  final String code;
}

enum UploadAction {
  /// Throw: PowerSync keeps the change and retries with back-off.
  retry,

  /// Keep the change in "Needs attention" and let the queue move on.
  park,
}

class UploadDecision {
  const UploadDecision.retry() : action = UploadAction.retry, reasonCode = null, serverCode = null;

  const UploadDecision.park(this.reasonCode, {this.serverCode}) : action = UploadAction.park;

  final UploadAction action;
  final String? reasonCode;

  /// The short code the server gave (`not_allowed`, `42501`, ...), for support. Never a message.
  final String? serverCode;

  @override
  String toString() => 'UploadDecision($action, $reasonCode, $serverCode)';
}

/// Decides, for an error raised while sending a change, whether to retry or to park it
/// (specs/002 research R6). Pure: no I/O, one case table in the tests.
///
/// A permanent refusal MUST be parked: a change that is never completed blocks the whole
/// upload queue forever, and the member behind it would stop everybody else's changes.
abstract class UploadClassifier {
  /// Unknown errors are retried this many times, then parked (R6).
  static const int maxAttempts = 20;

  /// [table] is the table the failed change was for; [canWrite] is whether the licence lets this
  /// PC write now. Together they turn a bare "refused" on the two tables whose row security
  /// checks the licence (`price_changes`, `queue_moves`) into a licence-ended park.
  static UploadDecision classify(
    Object error, {
    required int attempts,
    String? table,
    bool canWrite = true,
  }) {
    if (error is ChangeNotSendable) {
      return UploadDecision.park(SyncReasons.refusedByServer, serverCode: error.code);
    }
    if (error is AuthRetryableFetchException) {
      return const UploadDecision.retry();
    }
    if (error is AuthException) {
      // Refreshing the member's session failed: disabled, revoked, token reused.
      return UploadDecision.park(SyncReasons.memberSessionEnded, serverCode: error.code);
    }
    if (error is PostgrestException) {
      return _postgrest(error, attempts, table: table, canWrite: canWrite);
    }
    if (_isNetwork(error)) {
      return const UploadDecision.retry();
    }
    return attempts >= maxAttempts
        ? const UploadDecision.park(SyncReasons.couldNotSend)
        : const UploadDecision.retry();
  }

  static bool _isNetwork(Object e) {
    if (e is TimeoutException || e is SocketException || e is HttpException || e is TlsException) {
      return true;
    }
    final String type = e.runtimeType.toString();
    return type == 'ClientException' ||
        type == 'HandshakeException' ||
        type == 'WebSocketException';
  }

  /// The server refused the write because this build is below the minimum version, or this copy is not the
  /// store's while store-only is on (migrations 20270512010000 / 20270512010100, SQLSTATE 53400). Never parked:
  /// the change stays in the queue and goes up after the update or the move to the store build.
  static bool isVersionRefusal(Object error) =>
      error is PostgrestException &&
      (error.message.trim() == 'app_version_unsupported' ||
          error.message.trim() == 'install_source_not_allowed');

  static UploadDecision _postgrest(
    PostgrestException e,
    int attempts, {
    String? table,
    required bool canWrite,
  }) {
    final String code = (e.code ?? '').trim();
    if (isVersionRefusal(e)) {
      return const UploadDecision.retry();
    }
    // HTTP status codes that come back as the code when the body was not a Postgres error.
    if (RegExp(r'^5\d\d$').hasMatch(code) || code == '429' || code == '408') {
      return const UploadDecision.retry();
    }
    if (code == 'PGRST301' || code == 'PGRST303') {
      // The access token expired; the next attempt refreshes it. A token that stays refused is a
      // sign-in that no longer works: after the usual number of tries the change is parked instead
      // of being sent forever (and holding up every change behind it).
      return attempts >= maxAttempts
          ? UploadDecision.park(SyncReasons.memberSessionEnded, serverCode: code)
          : const UploadDecision.retry();
    }
    // Serialisation, deadlock, shutdown, cancelled statement, connection and resource
    // problems on the server are temporary.
    if (code == '40001' ||
        code == '40P01' ||
        code == '57014' ||
        code.startsWith('08') ||
        code.startsWith('53') ||
        code.startsWith('57P')) {
      return const UploadDecision.retry();
    }
    if (code == 'P0001' && e.message.trim() == 'not_allowed') {
      return const UploadDecision.park(SyncReasons.notAllowed, serverCode: 'not_allowed');
    }
    if (code == 'P0001' && e.message.trim() == 'licence_ended') {
      return const UploadDecision.park(SyncReasons.licenceEnded, serverCode: 'licence_ended');
    }
    if (code == '42501' &&
        !canWrite &&
        (table == Tables.priceChanges || table == Tables.queueMoves)) {
      return const UploadDecision.park(SyncReasons.licenceEnded, serverCode: '42501');
    }
    if (code == 'P0001') {
      final String reason = switch (e.message.trim()) {
        'use_rpc' => SyncReasons.useRpc,
        'bad_transition' => SyncReasons.badTransition,
        'approval_not_allowed' => SyncReasons.approvalNotAllowed,
        'approval_mode' => SyncReasons.approvalMode,
        'not_your_room' => SyncReasons.notYourRoom,
        'forbidden' => SyncReasons.bookingForbidden,
        'overbook_forbidden' => SyncReasons.overbookForbidden,
        'overbook_off' => SyncReasons.overbookOff,
        'immutable_field' => SyncReasons.immutableField,
        'stale_transition' => SyncReasons.staleTransition,
        'walk_in_only' => SyncReasons.walkInOnly,
        'doctor_day_closed' => SyncReasons.doctorDayClosed,
        'doctor_day_full' => SyncReasons.doctorDayFull,
        'doctor_leaves_early' => SyncReasons.doctorLeavesEarly,
        'doctor_away' => SyncReasons.doctorAway,
        'doctor_starts_late' => SyncReasons.doctorStartsLate,
        'absence_branch_scope' ||
        'absence_in_past' ||
        'absence_dates' ||
        'absence_too_long' ||
        'absence_window' => SyncReasons.absenceRefused,
        'arrivals_stopped' => SyncReasons.arrivalsStopped,
        'branch_not_allowed' => SyncReasons.branchNotAllowed,
        'assignee_not_in_branch' => SyncReasons.assigneeNotInBranch,
        _ => '',
      };
      if (reason.isNotEmpty) {
        return UploadDecision.park(reason, serverCode: e.message.trim());
      }
    }
    final String? merge = switch (code) {
      'P0009' => SyncReasons.contactMerged,
      'P0011' => SyncReasons.pregnancyNeedsFemale,
      'P0012' => SyncReasons.mergeTicketOpen,
      'P0010' => SyncReasons.refusedByServer,
      _ => null,
    };
    if (merge != null) {
      return UploadDecision.park(
        merge,
        serverCode: code == 'P0010' ? 'merge_chain_too_long' : code,
      );
    }
    if (code == '23514') {
      return const UploadDecision.park(SyncReasons.invalidValue, serverCode: '23514');
    }
    if (code == '42501' ||
        code.startsWith('23') ||
        code.startsWith('22') ||
        code == 'P0001' ||
        code.startsWith('PGRST') ||
        RegExp(r'^4\d\d$').hasMatch(code)) {
      final String serverCode = code == 'P0001' ? safeServerCode(e.message) : code;
      return UploadDecision.park(SyncReasons.refusedByServer, serverCode: serverCode);
    }
    return attempts >= maxAttempts
        ? UploadDecision.park(SyncReasons.couldNotSend, serverCode: code.isEmpty ? null : code)
        : const UploadDecision.retry();
  }
}
