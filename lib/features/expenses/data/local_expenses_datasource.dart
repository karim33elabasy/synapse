import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/expenses_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/files/upload_queue.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/doctor_pay/data/earnings_hook.dart';
import 'package:synapse/features/expenses/domain/account_expense_total.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/domain/expense_filter.dart';
import 'package:synapse/features/expenses/domain/rules/month_summary.dart';

/// Expenses on the PC (specs/014): live queries over synced rows, and insert-only writes that the
/// connector sends through `record_expense` (expenses) or `merge_row` (categories, templates).
class LocalExpensesDatasource {
  const LocalExpensesDatasource({required this.db, required this.identity});

  final AppDatabase db;
  final CurrentIdentity identity;

  /// The id two PCs give the same preset category (the server makes the same one).
  static String presetCategoryId(String orgId, String key) =>
      DeterministicId.global('${orgId}expense_cat|$key');

  static Map<String, dynamic> _json(Object? raw) {
    if (raw is String && raw.isNotEmpty) {
      try {
        final Object? j = jsonDecode(raw);
        if (j is Map<String, dynamic>) {
          return j;
        }
      } on FormatException {
        // treated as empty
      }
    }
    return const <String, dynamic>{};
  }

  static bool _bool(Object? v) => v == 1 || v == true || v == '1' || v == 'true';

  // ---- categories ---------------------------------------------------------------------------

  Stream<List<ExpenseCategory>> watchCategories() => db
      .watch(
        'SELECT * FROM ${Tables.expenseCategories} WHERE ${CommonCols.deletedAt} IS NULL ORDER BY sort, id',
      )
      .map((List<DbRow> rows) => rows.map(_category).toList());

  static ExpenseCategory _category(DbRow r) {
    final Map<String, dynamic> n = _json(r[ExpenseCategoriesCols.nameI18n]);
    return ExpenseCategory(
      id: r['id']! as String,
      nameAr: (n['ar'] as String?) ?? '',
      nameEn: (n['en'] as String?) ?? '',
      presetKey: r[ExpenseCategoriesCols.presetKey] as String?,
      sort: (r[ExpenseCategoriesCols.sort] as num?)?.toInt() ?? 0,
      desk: _bool(r[ExpenseCategoriesCols.desk]),
      isActive:
          r[ExpenseCategoriesCols.isActive] == null || _bool(r[ExpenseCategoriesCols.isActive]),
      // A row synced before the column existed: the preset's own scope.
      scope: r[ExpenseCategoriesCols.scope] == null
          ? ExpenseScope.ofPreset(r[ExpenseCategoriesCols.presetKey] as String?)
          : ExpenseScope.parse(r[ExpenseCategoriesCols.scope]),
    );
  }

  /// The bill photo added after the expense was saved (review C item 18): `(id, path)` of the first.
  Stream<({String id, String path})?> watchAttachment(String expenseId) => db
      .watch(
        'SELECT id, path FROM ${Tables.expenseAttachments} WHERE expense_id = ? '
        'ORDER BY created_at LIMIT 1',
        parameters: <Object?>[expenseId],
      )
      .map(
        (List<DbRow> rows) => rows.isEmpty
            ? null
            : (id: rows.first['id']! as String, path: rows.first['path']! as String),
      );

  /// Attaches a kept photo to a saved expense: the insert-only attachment row and its place in the
  /// upload line are written together.
  Future<void> attachPhoto(String expenseId, String localPath, String now) =>
      db.writeTransaction((DbTransaction tx) async {
        final String id = DeterministicId.of(identity.orgId, 'expense_attachment|$expenseId|$now');
        final String path = UploadQueue.expensePhotoPath(identity.orgId, id, localPath: localPath);
        await tx.insert(Tables.expenseAttachments, <String, Object?>{
          'id': id,
          'expense_id': expenseId,
          'path': path,
        });
        await UploadQueue.enqueueIn(
          tx,
          path: path,
          localPath: localPath,
          entity: Tables.expenseAttachments,
          entityId: id,
          now: now,
        );
      });

  Future<void> saveCategory(ExpenseCategory c) => db.writeTransaction((DbTransaction tx) async {
    final DbRow row = <String, Object?>{
      ExpenseCategoriesCols.nameI18n: jsonEncode(<String, String>{
        if (c.nameAr.trim().isNotEmpty) 'ar': c.nameAr.trim(),
        if (c.nameEn.trim().isNotEmpty) 'en': c.nameEn.trim(),
      }),
      ExpenseCategoriesCols.sort: c.sort,
      ExpenseCategoriesCols.desk: c.desk ? 1 : 0,
      ExpenseCategoriesCols.isActive: c.isActive ? 1 : 0,
      ExpenseCategoriesCols.scope: c.scope.wire,
    };
    final DbRow? old = await tx.getOptional(
      'SELECT id FROM ${Tables.expenseCategories} WHERE id = ?',
      <Object?>[c.id],
    );
    if (old == null) {
      await tx.insert(Tables.expenseCategories, <String, Object?>{'id': c.id, ...row});
    } else {
      await tx.update(Tables.expenseCategories, c.id, row);
    }
  });

  /// New order for every category: one transaction.
  Future<void> reorderCategories(List<String> ids) => db.writeTransaction((DbTransaction tx) async {
    for (int i = 0; i < ids.length; i++) {
      await tx.update(Tables.expenseCategories, ids[i], <String, Object?>{
        ExpenseCategoriesCols.sort: i + 1,
      });
    }
  });

  // ---- accounts -----------------------------------------------------------------------------

  /// Active money accounts, drawers included (with the PC they belong to).
  Stream<List<ExpenseAccount>> watchAccounts() => db
      .watch(
        'SELECT a.id, a.kind, a.name_i18n, a.device_id, a.branch_id, dev.name AS device_name, dev.code AS device_code '
        'FROM cash_accounts a LEFT JOIN devices dev ON dev.id = a.device_id '
        'WHERE a.deleted_at IS NULL AND (a.is_active IS NULL OR a.is_active = 1) ORDER BY a.kind, a.id',
      )
      .map(
        (List<DbRow> rows) => <ExpenseAccount>[
          for (final DbRow r in rows)
            ExpenseAccount(
              id: r['id']! as String,
              kind: (r['kind'] as String?) ?? 'safe',
              name: _accountName(r),
              deviceId: r['device_id'] as String?,
              branchId: r['branch_id'] as String?,
            ),
        ],
      );

  static String _accountName(DbRow r) {
    final Map<String, dynamic> n = _json(r['name_i18n']);
    final String name = (n['ar'] as String?) ?? (n['en'] as String?) ?? '';
    if (name.isNotEmpty) {
      return name;
    }
    return (r['device_name'] as String?) ?? (r['device_code'] as String?) ?? '';
  }

  /// This PC's open cash day and its drawer, or null when the drawer is closed.
  Stream<({String dayId, String accountId})?> watchOpenDay() => db
      .watch(
        'SELECT d.id, d.cash_account_id FROM cash_days d LEFT JOIN cash_day_closings c ON c.cash_day_id = d.id '
        'WHERE d.device_id = ? AND c.id IS NULL ORDER BY d.business_date DESC, d.opened_at DESC LIMIT 1',
        parameters: <Object?>[identity.deviceId],
      )
      .map(
        (List<DbRow> rows) => rows.isEmpty
            ? null
            : (
                dayId: rows.first['id']! as String,
                accountId: rows.first['cash_account_id']! as String,
              ),
      );

  // ---- expenses -----------------------------------------------------------------------------

  static const String _expenseSelect =
      "SELECT e.*, (CASE WHEN COALESCE(m.is_system, 0) = 1 THEN '${SystemMember.nameMarker}' ELSE m.display_name END) AS recorded_by_name, "
      '(SELECT r.id FROM expenses r WHERE r.reverses_expense_id = e.id LIMIT 1) AS reversed_by, '
      '(SELECT COUNT(*) FROM upload_queue q WHERE q.entity_id = e.id) AS photo_waiting, '
      "EXISTS (SELECT 1 FROM ${Tables.reviewFlags} f WHERE f.entity = 'expenses' AND f.entity_id = e.id "
      "AND f.status = 'open') AS to_review "
      'FROM expenses e LEFT JOIN members m ON m.id = e.recorded_by';

  Stream<List<Expense>> watchExpenses(ExpenseFilter f) {
    final List<String> where = <String>['e.spent_at >= ?', 'e.spent_at <= ?'];
    final List<Object?> args = <Object?>[f.fromDay, f.toDay];
    void add(String col, String? v) {
      if (v != null) {
        where.add('e.$col = ?');
        args.add(v);
      }
    }

    add(ExpensesCols.branchId, f.branchId);
    add(ExpensesCols.categoryId, f.categoryId);
    add(ExpensesCols.accountId, f.accountId);
    add(ExpensesCols.recordedBy, f.recordedBy);
    return db
        .watch(
          '$_expenseSelect WHERE ${where.join(' AND ')} ORDER BY e.spent_at DESC, e.created_at DESC LIMIT ${f.limit}',
          parameters: args,
        )
        .map((List<DbRow> rows) => rows.map(_expense).toList());
  }

  Future<Expense?> expenseById(String id) async {
    final DbRow? r = await db.getOptional('$_expenseSelect WHERE e.id = ?', <Object?>[id]);
    return r == null ? null : _expense(r);
  }

  static Expense _expense(DbRow r) {
    final String? photo = r[ExpensesCols.photoPath] as String?;
    return Expense(
      id: r['id']! as String,
      branchId: (r[ExpensesCols.branchId] as String?) ?? '',
      categoryId: (r[ExpensesCols.categoryId] as String?) ?? '',
      amountMinor: (r[ExpensesCols.amountMinor] as num?)?.toInt() ?? 0,
      accountId: (r[ExpensesCols.accountId] as String?) ?? '',
      spentAt: (r[ExpensesCols.spentAt] as String?) ?? '',
      recordedBy: (r[ExpensesCols.recordedBy] as String?) ?? '',
      createdAt:
          DateTime.tryParse((r[CommonCols.createdAt] as String?) ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      cashDayId: r[ExpensesCols.cashDayId] as String?,
      paidTo: r[ExpensesCols.paidTo] as String?,
      note: r[ExpensesCols.note] as String?,
      reference: r[ExpensesCols.reference] as String?,
      doctorId: r[ExpensesCols.doctorId] as String?,
      vatMinor: (r[ExpensesCols.vatMinor] as num?)?.toInt(),
      supplierTaxNo: r[ExpensesCols.supplierTaxNo] as String?,
      templateId: r[ExpensesCols.templateId] as String?,
      approvalId: r[ExpensesCols.approvalId] as String?,
      reversesExpenseId: r[ExpensesCols.reversesExpenseId] as String?,
      reason: r[ExpensesCols.reason] as String?,
      photoPath: photo,
      photoState: photo == null
          ? PhotoState.none
          : (((r['photo_waiting'] as num?) ?? 0) > 0 ? PhotoState.waiting : PhotoState.uploaded),
      reversedBy: r['reversed_by'] as String?,
      recordedByName: (r['recorded_by_name'] as String?) ?? '',
      deviceId: r[CommonCols.deviceId] as String?,
      toReview: _bool(r['to_review']),
      vendorId: r[ExpensesCols.vendorId] as String?,
      paysVendor: _bool(r[ExpensesCols.paysVendor]),
    );
  }

  /// Inserts one expense (never updated afterwards). Returns its id.
  Future<String> insertExpense({
    required String id,
    required String branchId,
    required String categoryId,
    required int amountMinor,
    required String currency,
    required String accountId,
    required String spentAt,
    String? cashDayId,
    String? paidTo,
    String? note,
    String? reference,
    String? doctorId,
    int? vatMinor,
    String? supplierTaxNo,
    String? templateId,
    String? approvalId,
    String? reversesExpenseId,
    String? reason,
    String? photoPath,
    String? photoLocalPath,
    String? invoiceLineId,
    String? vendorId,
    bool paysVendor = false,
  }) => db.writeTransaction((DbTransaction tx) async {
    String? clean(String? v) => v == null || v.trim().isEmpty ? null : v.trim();
    final String saved = await tx.insert(Tables.expenses, <String, Object?>{
      'id': id,
      ExpensesCols.branchId: branchId,
      ExpensesCols.categoryId: categoryId,
      ExpensesCols.amountMinor: amountMinor,
      ExpensesCols.currency: currency,
      ExpensesCols.accountId: accountId,
      ExpensesCols.cashDayId: cashDayId,
      ExpensesCols.paidTo: clean(paidTo),
      ExpensesCols.note: clean(note),
      ExpensesCols.reference: clean(reference),
      ExpensesCols.doctorId: doctorId,
      ExpensesCols.vatMinor: vatMinor,
      ExpensesCols.supplierTaxNo: clean(supplierTaxNo),
      ExpensesCols.templateId: templateId,
      ExpensesCols.approvalId: approvalId,
      ExpensesCols.reversesExpenseId: reversesExpenseId,
      ExpensesCols.reason: clean(reason),
      ExpensesCols.photoPath: photoPath,
      ExpensesCols.spentAt: spentAt,
      ExpensesCols.recordedBy: identity.memberId,
      ExpensesCols.invoiceLineId: invoiceLineId,
      ExpensesCols.vendorId: vendorId,
      ExpensesCols.paysVendor: vendorId != null && paysVendor ? 1 : 0,
    });
    // The bill photo's place in the upload line, in the same transaction (review C item 18).
    if (photoPath != null && photoLocalPath != null) {
      final DbRow? stamp = await tx.getOptional(
        'SELECT ${CommonCols.createdAt} AS at FROM ${Tables.expenses} WHERE id = ?',
        <Object?>[saved],
      );
      await UploadQueue.enqueueIn(
        tx,
        path: photoPath,
        localPath: photoLocalPath,
        entity: Tables.expenses,
        entityId: saved,
        now: (stamp?['at'] as String?) ?? spentAt,
      );
    }
    // A lab bill linked to a patient's service corrects the doctor's share on its day (specs/015
    // T028); reversing it takes the correction back.
    final EarningsHook hook = EarningsHook(orgId: identity.orgId);
    if (invoiceLineId != null && amountMinor > 0) {
      await hook.afterLabBill(
        tx,
        expenseId: saved,
        lineId: invoiceLineId,
        amountMinor: amountMinor,
        spentOn: spentAt,
      );
    }
    if (reversesExpenseId != null) {
      await hook.afterLabBillReversed(
        tx,
        reversalId: saved,
        originalId: reversesExpenseId,
        on: spentAt,
      );
    }
    return saved;
  });

  /// The last names expenses were paid to (suggestions in the quick sheet).
  Future<List<String>> recentPayees({int limit = 10}) async {
    final List<DbRow> rows = await db.getAll(
      'SELECT paid_to, MAX(created_at) AS at FROM ${Tables.expenses} WHERE paid_to IS NOT NULL AND paid_to <> \'\' '
      'GROUP BY paid_to ORDER BY at DESC LIMIT ?',
      <Object?>[limit],
    );
    return <String>[for (final DbRow r in rows) r['paid_to']! as String];
  }

  /// How often this member used each category in the last 30 days (quick-sheet order).
  Future<Map<String, int>> myCategoryUse() async {
    final List<DbRow> rows = await db.getAll(
      'SELECT category_id, COUNT(*) AS n FROM ${Tables.expenses} '
      "WHERE recorded_by = ? AND created_at >= datetime('now', '-30 days') AND amount_minor > 0 GROUP BY category_id",
      <Object?>[identity.memberId],
    );
    return <String, int>{
      for (final DbRow r in rows) r['category_id']! as String: (r['n'] as num?)?.toInt() ?? 0,
    };
  }

  // ---- templates ----------------------------------------------------------------------------

  Stream<List<ExpenseTemplate>> watchTemplates() => db
      .watch(
        'SELECT * FROM ${Tables.expenseTemplates} WHERE ${CommonCols.deletedAt} IS NULL ORDER BY day_of_month, id',
      )
      .map(
        (List<DbRow> rows) => <ExpenseTemplate>[
          for (final DbRow r in rows)
            ExpenseTemplate(
              id: r['id']! as String,
              branchId: (r[ExpenseTemplatesCols.branchId] as String?) ?? '',
              categoryId: (r[ExpenseTemplatesCols.categoryId] as String?) ?? '',
              amountMinor: (r[ExpenseTemplatesCols.amountMinor] as num?)?.toInt() ?? 0,
              accountId: (r[ExpenseTemplatesCols.accountId] as String?) ?? '',
              dayOfMonth: (r[ExpenseTemplatesCols.dayOfMonth] as num?)?.toInt() ?? 1,
              paidTo: r[ExpenseTemplatesCols.paidTo] as String?,
              note: r[ExpenseTemplatesCols.note] as String?,
              isActive:
                  r[ExpenseTemplatesCols.isActive] == null ||
                  _bool(r[ExpenseTemplatesCols.isActive]),
            ),
        ],
      );

  /// Template ids with an expense recorded in the month starting with [monthPrefix] (`yyyy-MM`).
  Stream<Set<String>> watchRecordedTemplates(String monthPrefix) => db
      .watch(
        'SELECT DISTINCT template_id FROM ${Tables.expenses} WHERE template_id IS NOT NULL AND amount_minor > 0 '
        'AND spent_at LIKE ? AND id NOT IN (SELECT reverses_expense_id FROM ${Tables.expenses} '
        'WHERE reverses_expense_id IS NOT NULL)',
        parameters: <Object?>['$monthPrefix%'],
      )
      .map((List<DbRow> rows) => <String>{for (final DbRow r in rows) r['template_id']! as String});

  Future<void> saveTemplate(ExpenseTemplate t) => db.writeTransaction((DbTransaction tx) async {
    final DbRow row = <String, Object?>{
      ExpenseTemplatesCols.branchId: t.branchId,
      ExpenseTemplatesCols.categoryId: t.categoryId,
      ExpenseTemplatesCols.amountMinor: t.amountMinor,
      ExpenseTemplatesCols.accountId: t.accountId,
      ExpenseTemplatesCols.paidTo: t.paidTo == null || t.paidTo!.trim().isEmpty
          ? null
          : t.paidTo!.trim(),
      ExpenseTemplatesCols.note: t.note == null || t.note!.trim().isEmpty ? null : t.note!.trim(),
      ExpenseTemplatesCols.dayOfMonth: t.dayOfMonth,
      ExpenseTemplatesCols.isActive: t.isActive ? 1 : 0,
    };
    final DbRow? old = await tx.getOptional(
      'SELECT id FROM ${Tables.expenseTemplates} WHERE id = ?',
      <Object?>[t.id],
    );
    if (old == null) {
      await tx.insert(Tables.expenseTemplates, <String, Object?>{'id': t.id, ...row});
    } else {
      await tx.update(Tables.expenseTemplates, t.id, row);
    }
  });

  // ---- the month ----------------------------------------------------------------------------

  /// Payments, refunds and expenses between two clinic days (inclusive), for the month page. A
  /// payment's day is its cash day's working date, else the date it was paid.
  Stream<List<MonthMoneyRow>> watchMonthRows(String fromDay, String toDay) => db
      .watch(
        'SELECT COALESCE(d.business_date, substr(p.paid_at, 1, 10)) AS day, p.branch_id, p.amount_minor, '
        "NULL AS category_id, 0 AS vat_minor, CASE WHEN p.kind = 'refund' THEN 1 ELSE 0 END AS refund "
        'FROM payments p LEFT JOIN cash_days d ON d.id = p.cash_day_id '
        'WHERE COALESCE(d.business_date, substr(p.paid_at, 1, 10)) BETWEEN ? AND ? '
        'UNION ALL '
        'SELECT e.spent_at AS day, e.branch_id, e.amount_minor, e.category_id, COALESCE(e.vat_minor, 0), 0 '
        'FROM expenses e WHERE e.spent_at BETWEEN ? AND ?',
        parameters: <Object?>[fromDay, toDay, fromDay, toDay],
      )
      .map(
        (List<DbRow> rows) => <MonthMoneyRow>[
          for (final DbRow r in rows)
            MonthMoneyRow(
              day: (r['day'] as String?) ?? '',
              branchId: (r['branch_id'] as String?) ?? '',
              amountMinor: (r['amount_minor'] as num?)?.toInt() ?? 0,
              categoryId: r['category_id'] as String?,
              vatMinor: (r['vat_minor'] as num?)?.toInt() ?? 0,
              refund: _bool(r['refund']),
            ),
        ],
      );

  /// Expenses per non-drawer account on [day] (`yyyy-MM-dd`), net of reversals (FR-015).
  Stream<List<AccountExpenseTotal>> watchAccountTotals(String day) => db
      .watch(
        'SELECT a.id, a.kind, a.name_i18n, SUM(e.amount_minor) AS total FROM ${Tables.expenses} e '
        "JOIN cash_accounts a ON a.id = e.account_id WHERE e.spent_at = ? AND a.kind <> 'drawer' "
        'GROUP BY a.id, a.kind, a.name_i18n HAVING SUM(e.amount_minor) <> 0 ORDER BY a.kind, a.id',
        parameters: <Object?>[day],
      )
      .map(
        (List<DbRow> rows) => <AccountExpenseTotal>[
          for (final DbRow r in rows)
            AccountExpenseTotal(
              accountId: r['id']! as String,
              kind: (r['kind'] as String?) ?? 'safe',
              name: _accountName(r),
              totalMinor: (r['total'] as num?)?.toInt() ?? 0,
            ),
        ],
      );

  // ---- clinic settings ----------------------------------------------------------------------

  /// `organizations.settings.expenses.record_vat`; without a stored value, on for SA, AE, BH and OM.
  Stream<bool> watchRecordVat() =>
      db.watch('SELECT settings FROM ${Tables.organizations} LIMIT 1').map((List<DbRow> rows) {
        if (rows.isEmpty) {
          return false;
        }
        final Map<String, dynamic> s = _json(rows.first['settings']);
        final Object? e = s['expenses'];
        if (e is Map && e['record_vat'] is bool) {
          return e['record_vat'] as bool;
        }
        final Object? country = s['country'];
        return const <String>{'SA', 'AE', 'BH', 'OM'}.contains('$country'.toUpperCase());
      });

  /// The clinic's currency (expenses carry it, the server checks it).
  Future<String> currency() async =>
      ((await db.getOptional('SELECT currency FROM ${Tables.organizations} LIMIT 1'))?['currency']
          as String?) ??
      'EGP';
}
