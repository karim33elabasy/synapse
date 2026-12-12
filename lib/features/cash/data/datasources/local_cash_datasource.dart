import 'dart:async';
import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/open_cash_day.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/sync/data/server_time_service.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/cash/data/datasources/cash_sql.dart';
import 'package:synapse/features/cash/data/models/cash_models.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/domain/failures/cash_failures.dart';
import 'package:synapse/features/cash/domain/params/cash_params.dart';
import 'package:synapse/features/cash/domain/rules/cash_rules.dart';

typedef _Read = Future<List<DbRow>> Function(String sql, [List<Object?> parameters]);

/// The cash day on this PC (specs/006 research R1–R8). Every action is one transaction; cash day, closing
/// and transfer rows are only ever inserted, never updated or deleted (constitution III).
class LocalCashDatasource implements OpenCashDay {
  const LocalCashDatasource({
    required this.db,
    required this.identity,
    required this.clock,
    required this.serverTime,
  });

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;
  final ServerTimeService serverTime;

  String get _stamp => clock.now().toUtc().toIso8601String();

  String get _drawerId => DeterministicId.of(identity.orgId, 'drawer:${identity.deviceId}');

  static String? _blank(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();

  // ---- reads ----

  /// This PC's open day with its numbers; null when there is none.
  Stream<CashDayView?> watchOpenDay() => db
      .watch(CashSql.openDayOfDevice, parameters: <Object?>[identity.deviceId])
      .asyncMap((List<DbRow> rows) async {
        if (rows.isEmpty) {
          return null;
        }
        return _fill(db.getAll, rows.first);
      });

  Stream<List<CashDayView>> watchDays({required bool allPcs, int limit = 60}) => db
      .watch(CashSql.recentDays, parameters: <Object?>[limit])
      .map(
        (List<DbRow> rows) => <CashDayView>[
          for (final DbRow r in rows)
            if (allPcs || r['device_id'] == identity.deviceId) CashModels.view(r),
        ],
      );

  /// Days still open on any PC of the clinic (the owner can close them).
  Stream<List<CashDayView>> watchOpenDays() => db
      .watch(CashSql.openDays)
      .map((List<DbRow> rows) => rows.map((DbRow r) => CashModels.view(r)).toList());

  Future<CashDayView?> loadView(String dayId) async {
    final DbRow? r = (await db.getAll(CashSql.dayById, <Object?>[dayId])).firstOrNull;
    return r == null ? null : _fill(db.getAll, r);
  }

  Stream<List<CashAccount>> watchAccounts() =>
      db.watch(CashSql.accounts).map((List<DbRow> rows) => rows.map(CashModels.account).toList());

  /// The last closing's counted amount on this PC: shown only after the opening count (blind).
  Future<int?> previousClosing() async {
    final DbRow? r = await db.getOptional(CashSql.lastClosingOfDevice, <Object?>[
      identity.deviceId,
    ]);
    return r == null ? null : (r['counted'] as num?)?.toInt();
  }

  Stream<CashSettings> watchSettings() => db
      .watch('SELECT settings FROM ${Tables.organizations} LIMIT 1')
      .map((List<DbRow> rows) => _settingsOf(rows.firstOrNull?['settings']));

  Future<CashSettings> settings() async => _settingsOf(
    (await db.getOptional('SELECT settings FROM ${Tables.organizations} LIMIT 1'))?['settings'],
  );

  static CashSettings _settingsOf(Object? raw) {
    Object? decoded;
    try {
      decoded = jsonDecode((raw as String?) ?? '{}');
    } on Object {
      decoded = null;
    }
    final Object? cash = decoded is Map<String, dynamic> ? decoded['cash'] : null;
    return CashSettings.fromJson(cash is Map<String, dynamic> ? cash : null);
  }

  Future<CashDayView> _fill(_Read read, DbRow row) async {
    final String id = row['id'] as String;
    final List<DbRow> methodRows = await read(CashSql.methodsOfDay, <Object?>[id]);
    final List<DbRow> transferRows = await read(CashSql.transfersOfDay, <Object?>[id]);
    final List<DbRow> expenseRows = await read(CashSql.expensesOfDay, <Object?>[id]);
    final CashDay day = CashModels.day(row);
    final List<MethodTotal> live = <MethodTotal>[
      for (final DbRow m in methodRows)
        MethodTotal(
          methodId: m['method_id'] as String,
          kind: (m['kind'] as String?) ?? 'other',
          count: (m['n'] as num?)?.toInt() ?? 0,
          totalMinor: (m['total'] as num?)?.toInt() ?? 0,
        ),
    ];
    // A closed day keeps the totals (and ticks) it was closed with.
    final List<MethodTotal> methods = day.closing != null && day.closing!.methodTotals.isNotEmpty
        ? day.closing!.methodTotals
        : live;
    return CashModels.view(
      row,
      methods: methods,
      transfers: transferRows.map(CashModels.transfer).toList(),
      expenses: expenseRows.map(CashModels.dayExpense).toList(),
    );
  }

  /// The closing report of a day: its numbers and the names printed on it.
  Future<ClosingReport> closingReport(String dayId) async {
    final CashDayView? view = await loadView(dayId);
    if (view == null) {
      throw const NotFoundFailure();
    }
    final DbRow? org = await db.getOptional(
      'SELECT name, currency, settings FROM ${Tables.organizations} LIMIT 1',
    );
    final DbRow? branch = await db.getOptional(
      'SELECT name FROM ${Tables.branches} WHERE id = ?',
      <Object?>[view.day.branchId],
    );
    Future<String> member(String id) async =>
        ((await db.getOptional(
              'SELECT ${SystemMember.nameSql('m')} AS display_name '
              'FROM ${Tables.members} m WHERE m.id = ?',
              <Object?>[id],
            ))?['display_name']
            as String?) ??
        '';
    Object? money;
    try {
      final Object? d = jsonDecode((org?['settings'] as String?) ?? '{}');
      money = d is Map<String, dynamic> ? d['money'] : null;
    } on Object {
      money = null;
    }
    final List<DbRow> accountRows = await db.getAll('SELECT * FROM ${Tables.cashAccounts}');
    final List<DbRow> methodRows = await db.getAll(
      'SELECT id, code, name_i18n FROM ${Tables.paymentMethods}',
    );
    return ClosingReport(
      view: view,
      clinicName: (org?['name'] as String?) ?? '',
      branchName: (branch?['name'] as String?) ?? '',
      currency: (org?['currency'] as String?) ?? 'EGP',
      paperA4: money is Map<String, dynamic> && money['paper'] == 'A4',
      openedByName: await member(view.day.openedBy),
      closedByName: view.day.closing == null ? '' : await member(view.day.closing!.closedBy),
      accounts: <String, CashAccount>{
        for (final DbRow r in accountRows) r['id'] as String: CashModels.account(r),
      },
      methodNames: <String, ({String code, String nameAr, String nameEn})>{
        for (final DbRow r in methodRows) r['id'] as String: _methodNames(r),
      },
    );
  }

  static ({String code, String nameAr, String nameEn}) _methodNames(DbRow r) {
    Map<String, dynamic> names = <String, dynamic>{};
    try {
      final Object? d = jsonDecode((r['name_i18n'] as String?) ?? '{}');
      if (d is Map<String, dynamic>) {
        names = d;
      }
    } on Object {
      // shown with the starting words
    }
    return (
      code: (r['code'] as String?) ?? '',
      nameAr: (names['ar'] as String?) ?? '',
      nameEn: (names['en'] as String?) ?? '',
    );
  }

  // ---- the port billing uses ----

  @override
  Future<bool> requireOpenDay(DbTransaction tx) async => (await _settingsIn(tx)).requireOpenDay;

  @override
  Future<int?> expectedMinor(DbTransaction tx) async {
    final DbRow? open = (await tx.getAll(CashSql.openDayOfDevice, <Object?>[
      identity.deviceId,
    ])).firstOrNull;
    return open == null ? null : (await _fill(tx.getAll, open)).expectedMinor;
  }

  @override
  Future<String?> openDayId(DbTransaction tx) async {
    final DbRow? open = (await tx.getAll(CashSql.openDayOfDevice, <Object?>[
      identity.deviceId,
    ])).firstOrNull;
    if (open != null) {
      return open['id'] as String;
    }
    final CashSettings s = await _settingsIn(tx);
    if (s.requireOpenDay) {
      return null;
    }
    // The clinic lets cash in without an open day: one opens by itself (opening 0) and is flagged "auto".
    // Only the first of the date: after a receptionist closes, the next one opens their vault on purpose.
    final String date = WorkingDate.of(clock.now().toLocal(), s.dayChangeHour);
    final DbRow? same = await tx.getOptional(
      'SELECT id FROM cash_days WHERE device_id = ? AND business_date = ?',
      <Object?>[identity.deviceId, date],
    );
    if (same != null) {
      return null;
    }
    return _insertDay(
      tx,
      businessDate: date,
      opening: 0,
      previous: null,
      reason: null,
      counts: const <int, int>{},
      auto: true,
    );
  }

  // ---- actions ----

  Future<String> openDay(OpenDayParams p) async {
    // Read before the transaction: the local clock guard must not wait on the write lock.
    final DateTime? lastServer = await serverTime.read();
    return db.writeTransaction((DbTransaction tx) async {
      final CashSettings s = await _settingsIn(tx);
      final DbRow? openRow = (await tx.getAll(CashSql.openDayOfDevice, <Object?>[
        identity.deviceId,
      ])).firstOrNull;
      final CashDay? open = openRow == null ? null : CashModels.day(openRow);
      final DayGuardResult g = DayGuard.check(
        lastServer: lastServer,
        now: clock.now(),
        open: open,
        today: p.businessDate,
      );
      switch (g) {
        case DayGuardResult.clockBehind:
          throw const ClockBehindFailure();
        case DayGuardResult.alreadyOpen:
          throw const AlreadyOpenFailure();
        case DayGuardResult.previousOpen:
          throw PreviousDayOpenFailure(open!.businessDate);
        case DayGuardResult.ok:
          break;
      }
      // Many vaults a day: each receptionist opens their own after the last one was closed (one open at a time).
      final DbRow? last = await tx.getOptional(CashSql.lastClosingOfDevice, <Object?>[
        identity.deviceId,
      ]);
      final int? previous = (last?['counted'] as num?)?.toInt();
      final String? reason = _blank(p.differenceReason);
      if (p.countedMinor < 0) {
        throw const ValidationFailure(field: 'counted', messageKey: CashStrings.errBadAmount);
      }
      if (previous != null && previous != p.countedMinor && reason == null) {
        throw const ValidationFailure(field: 'reason', messageKey: CashStrings.errNeedsReason);
      }
      // `s` is read for its day change hour only through the screen; the datasource keeps the chosen date.
      assert(s.dayChangeHour >= 0);
      return _insertDay(
        tx,
        businessDate: p.businessDate,
        opening: p.countedMinor,
        previous: previous,
        reason: reason,
        counts: p.countDetails,
        auto: false,
      );
    });
  }

  Future<String> _insertDay(
    DbTransaction tx, {
    required String businessDate,
    required int opening,
    required int? previous,
    required String? reason,
    required Map<int, int> counts,
    required bool auto,
  }) async {
    await _ensureDrawer(tx);
    final String id = await tx.insert(Tables.cashDays, <String, Object?>{
      'branch_id': identity.branchId,
      'cash_account_id': _drawerId,
      'business_date': businessDate,
      'opening_minor': opening,
      'previous_closing_minor': previous,
      'opening_difference_reason': reason,
      'count_details': jsonEncode(<String, int>{
        for (final MapEntry<int, int> e in counts.entries) '${e.key}': e.value,
      }),
      'opened_by': identity.memberId,
      'opened_at': _stamp,
      'auto_opened': auto ? 1 : 0,
    });
    await _audit(tx, 'cash_days', 'cash_day_opened', id, <String, Object?>{
      'opening_minor': opening,
      'previous_closing_minor': previous,
      'business_date': businessDate,
      'auto': auto,
    }, reason);
    return id;
  }

  Future<void> _ensureDrawer(DbTransaction tx) async {
    final DbRow? have = await tx.getOptional('SELECT id FROM cash_accounts WHERE id = ?', <Object?>[
      _drawerId,
    ]);
    if (have != null) {
      return;
    }
    await tx.insert(Tables.cashAccounts, <String, Object?>{
      'id': _drawerId,
      'branch_id': identity.branchId,
      'kind': 'drawer',
      'name_i18n': '{}',
      'is_active': 1,
    });
  }

  Future<String> closeDay(CloseDayParams p) async {
    final DateTime? lastServer = await serverTime.read();
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? row = (await tx.getAll(CashSql.dayById, <Object?>[p.dayId])).firstOrNull;
      if (row == null) {
        throw const NotFoundFailure();
      }
      final CashDayView view = await _fill(tx.getAll, row);
      if (!view.day.isOpen) {
        throw const DayAlreadyClosedFailure();
      }
      if (!DayGuard.clockOk(lastServer: lastServer, now: clock.now())) {
        throw const ClockBehindFailure();
      }
      if (p.countedMinor < 0) {
        throw const ValidationFailure(field: 'counted', messageKey: CashStrings.errBadAmount);
      }
      final int expected = view.expectedMinor;
      final int diff = CashMath.difference(counted: p.countedMinor, expected: expected);
      final String? reason = _blank(p.differenceReason);
      if (diff != 0 && reason == null) {
        throw const ValidationFailure(field: 'reason', messageKey: CashStrings.errNeedsReason);
      }
      final List<MethodTotal> totals = <MethodTotal>[
        for (final MethodTotal m in view.methods)
          m.withMatches(p.methodChecks.containsKey(m.methodId) ? p.methodChecks[m.methodId] : null),
      ];
      final bool elsewhere = view.day.deviceId != identity.deviceId;
      final String id = await tx.insert(Tables.cashDayClosings, <String, Object?>{
        'cash_day_id': p.dayId,
        'counted_minor': p.countedMinor,
        'expected_minor': expected,
        'difference_minor': diff,
        'difference_reason': reason,
        'method_totals': jsonEncode(<Object?>[for (final MethodTotal m in totals) m.toJson()]),
        'count_details': jsonEncode(<String, int>{
          for (final MapEntry<int, int> e in p.countDetails.entries) '${e.key}': e.value,
        }),
        'closed_by': identity.memberId,
        'closed_at': _stamp,
        'closed_elsewhere': elsewhere ? 1 : 0,
      });
      await _audit(tx, 'cash_day_closings', 'cash_day_closed', id, <String, Object?>{
        'cash_day_id': p.dayId,
        'counted_minor': p.countedMinor,
        'expected_minor': expected,
        'difference_minor': diff,
        'elsewhere': elsewhere,
      }, reason);
      return id;
    });
  }

  /// Money put into this PC's open drawer (review C item 20): change, or cash from the owner, the
  /// safe or the bank, with a reason. Insert-only; the owner confirms it later ([confirmCashIn]).
  Future<String> cashIn({
    required int amountMinor,
    required String source,
    required String reason,
  }) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? row = (await tx.getAll(CashSql.openDayOfDevice, <Object?>[
        identity.deviceId,
      ])).firstOrNull;
      if (row == null) {
        throw const CashDayNotOpenFailure();
      }
      if (amountMinor <= 0) {
        throw const ValidationFailure(field: 'amount', messageKey: CashStrings.errBadAmount);
      }
      final String why = reason.trim();
      if (why.isEmpty || why.length > 200) {
        throw const ValidationFailure(field: 'reason', messageKey: CashStrings.inReasonNeeded);
      }
      return tx.insert(Tables.cashIns, <String, Object?>{
        'cash_day_id': row['id'],
        'amount_minor': amountMinor,
        'source': source,
        'reason': why,
        'moved_by': identity.memberId,
        'moved_at': _stamp,
      });
    });
  }

  /// Money put into a drawer that the owner has not answered yet (newest first).
  Stream<List<CashInRow>> watchCashInsToConfirm() => db
      .watch(
        'SELECT ci.id, ci.amount_minor, ci.source, ci.reason, ci.moved_at, '
        "COALESCE(m.display_name, '') AS who FROM cash_ins ci "
        'LEFT JOIN members m ON m.id = ci.moved_by '
        'WHERE NOT EXISTS (SELECT 1 FROM cash_in_confirms k WHERE k.cash_in_id = ci.id) '
        'ORDER BY ci.moved_at DESC LIMIT 50',
      )
      .map(
        (List<DbRow> rows) => <CashInRow>[
          for (final DbRow r in rows)
            CashInRow(
              id: r['id']! as String,
              amountMinor: (r['amount_minor'] as num?)?.toInt() ?? 0,
              source: (r['source'] as String?) ?? 'other',
              reason: (r['reason'] as String?) ?? '',
              movedAt: (r['moved_at'] as String?) ?? '',
              who: (r['who'] as String?) ?? '',
            ),
        ],
      );

  /// Non-cash money taken in the last 30 days through a method with no destination account: it sits in no account's
  /// total, so the day's reconciliation lists it (QA fix B, F12). Refunds count against it.
  Stream<({int count, int totalMinor})> watchUnassigned() => db
      .watch(
        'SELECT COUNT(*) AS n, COALESCE(SUM(p.amount_minor), 0) AS total FROM ${Tables.payments} p '
        'JOIN ${Tables.paymentMethods} m ON m.id = p.payment_method_id '
        "WHERE m.kind <> 'cash' AND p.account_id IS NULL "
        "AND substr(p.paid_at, 1, 10) >= date('now', '-30 day')",
      )
      .map(
        (List<DbRow> rows) => (
          count: rows.isEmpty ? 0 : ((rows.first['n'] as num?) ?? 0).toInt(),
          totalMinor: rows.isEmpty ? 0 : ((rows.first['total'] as num?) ?? 0).toInt(),
        ),
      );

  /// The owner's answer: received it ([ok]) or not (kept and flagged for review).
  Future<void> confirmCashIn(String cashInId, {required bool ok}) =>
      db.writeTransaction((DbTransaction tx) async {
        await tx.insert(Tables.cashInConfirms, <String, Object?>{
          'cash_in_id': cashInId,
          'ok': ok ? 1 : 0,
        });
      });

  Future<String> transfer(TransferParams p) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? row = (await tx.getAll(CashSql.openDayOfDevice, <Object?>[
        identity.deviceId,
      ])).firstOrNull;
      if (row == null) {
        throw const CashDayNotOpenFailure();
      }
      if (p.amountMinor <= 0) {
        throw const ValidationFailure(field: 'amount', messageKey: CashStrings.errBadAmount);
      }
      final DbRow? to = await tx.getOptional(
        "SELECT id FROM cash_accounts WHERE id = ? AND kind <> 'drawer' AND is_active = 1 AND deleted_at IS NULL",
        <Object?>[p.toAccountId],
      );
      if (to == null) {
        throw const ValidationFailure(field: 'account', messageKey: CashStrings.errBadAccount);
      }
      final CashDayView view = await _fill(tx.getAll, row);
      if (p.amountMinor > view.expectedMinor && !p.confirmedOverExpected) {
        throw OverExpectedFailure(view.expectedMinor);
      }
      await _ensureDrawer(tx);
      final String id = await tx.insert(Tables.cashTransfers, <String, Object?>{
        'cash_day_id': view.day.id,
        'from_account_id': _drawerId,
        'to_account_id': p.toAccountId,
        'amount_minor': p.amountMinor,
        'note': _blank(p.note),
        'moved_by': identity.memberId,
        'moved_at': _stamp,
      });
      await _audit(tx, 'cash_transfers', 'cash_transfer_made', id, <String, Object?>{
        'amount_minor': p.amountMinor,
        'to_account_id': p.toAccountId,
      }, _blank(p.note));
      return id;
    });
  }

  /// The owner reverses a transfer. The reversal goes on today's open day (a correction is never written
  /// into a closed one) and gives the cash back to that drawer's expected total.
  Future<String> reverseTransfer(ReverseTransferParams p) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? t = await tx.getOptional('SELECT * FROM cash_transfers WHERE id = ?', <Object?>[
        p.transferId,
      ]);
      if (t == null) {
        throw const NotFoundFailure();
      }
      final CashTransfer original = CashModels.transfer(t);
      if (original.isReversal) {
        throw const NotFoundFailure();
      }
      final DbRow? done = await tx.getOptional(
        'SELECT id FROM cash_transfers WHERE reverses_transfer_id = ?',
        <Object?>[p.transferId],
      );
      if (done != null) {
        throw const TransferAlreadyReversedFailure();
      }
      final String? reason = _blank(p.reason);
      if (reason == null) {
        throw const ValidationFailure(field: 'reason', messageKey: CashStrings.errNeedsReason);
      }
      final DbRow? open = (await tx.getAll(CashSql.openDayOfDevice, <Object?>[
        identity.deviceId,
      ])).firstOrNull;
      if (open == null) {
        throw const CashDayNotOpenFailure();
      }
      final String id = await tx.insert(Tables.cashTransfers, <String, Object?>{
        'cash_day_id': open['id'],
        'from_account_id': original.fromAccountId,
        'to_account_id': original.toAccountId,
        'amount_minor': -original.amountMinor,
        'reverses_transfer_id': original.id,
        'reason': reason,
        'moved_by': identity.memberId,
        'moved_at': _stamp,
      });
      await _audit(tx, 'cash_transfers', 'cash_transfer_reversed', id, <String, Object?>{
        'reverses': original.id,
        'amount_minor': original.amountMinor,
      }, reason);
      return id;
    });
  }

  Future<String> saveAccount(SaveAccountParams p) {
    return db.writeTransaction((DbTransaction tx) async {
      final String ar = p.nameAr.trim();
      final String en = p.nameEn.trim();
      if (ar.length > 60 || en.length > 60) {
        throw const ValidationFailure(field: 'name', messageKey: CashStrings.errBadAccount);
      }
      final String names = jsonEncode(<String, String>{
        if (ar.isNotEmpty) 'ar': ar,
        if (en.isNotEmpty) 'en': en,
      });
      final String id;
      if (p.id == null) {
        id = await tx.insert(Tables.cashAccounts, <String, Object?>{
          'branch_id': identity.branchId,
          'kind': p.kind,
          'name_i18n': names,
          'is_active': p.isActive ? 1 : 0,
        });
      } else {
        id = p.id!;
        await tx.update(Tables.cashAccounts, id, <String, Object?>{
          'name_i18n': names,
          'is_active': p.isActive ? 1 : 0,
        });
      }
      await _audit(tx, 'cash_accounts', 'cash_settings_changed', id, <String, Object?>{
        'kind': p.kind,
        'active': p.isActive,
      }, null);
      return id;
    });
  }

  Future<CashSettings> _settingsIn(DbTransaction tx) async => _settingsOf(
    (await tx.getOptional('SELECT settings FROM ${Tables.organizations} LIMIT 1'))?['settings'],
  );

  Future<void> _audit(
    DbTransaction tx,
    String entity,
    String action,
    String entityId,
    Map<String, Object?> diff,
    String? reason,
  ) {
    return tx.insert(Tables.auditLog, <String, Object?>{
      'actor_member_id': identity.memberId,
      'entity': entity,
      'entity_id': entityId,
      'action': action,
      'diff': jsonEncode(diff),
      'reason': reason,
      'at': _stamp,
    });
  }
}
