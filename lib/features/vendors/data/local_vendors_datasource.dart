import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/expenses_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/files/upload_queue.dart';
import 'package:synapse/features/doctor_pay/data/earnings_hook.dart';
import 'package:synapse/features/vendors/domain/vendor_entities.dart';

/// Vendors on the PC: live queries over synced rows, the card saved through `merge_row`, and bills on
/// account written insert-only (the connector sends them through `record_vendor_bill`).
class LocalVendorsDatasource {
  const LocalVendorsDatasource({required this.db, required this.identity});

  final AppDatabase db;
  final CurrentIdentity identity;

  static bool _bool(Object? v) => v == 1 || v == true || v == '1' || v == 'true';

  static String? _clean(String? v) => v == null || v.trim().isEmpty ? null : v.trim();

  /// Where a vendor bill's picture or PDF lives in the clinic's bucket (the expenses folder, so the
  /// same storage rules apply).
  static String billFilePath(String orgId, String billId, {String extension = 'jpg'}) =>
      '$orgId/expenses/vb-$billId.$extension';

  // ---- vendors ------------------------------------------------------------------------------

  Stream<List<Vendor>> watchVendors() => db
      .watch(
        'SELECT * FROM ${Tables.vendors} WHERE ${CommonCols.deletedAt} IS NULL '
        'ORDER BY ${VendorsCols.name} COLLATE NOCASE',
      )
      .map((List<DbRow> rows) => rows.map(_vendor).toList());

  static Vendor _vendor(DbRow r) => Vendor(
    id: r['id']! as String,
    name: (r[VendorsCols.name] as String?) ?? '',
    kind: VendorKind.parse(r[VendorsCols.kind]),
    phone: (r[VendorsCols.phone] as String?) ?? '',
    phone2: (r[VendorsCols.phone2] as String?) ?? '',
    address: (r[VendorsCols.address] as String?) ?? '',
    taxNo: (r[VendorsCols.taxNo] as String?) ?? '',
    notes: (r[VendorsCols.notes] as String?) ?? '',
    defaultCategoryId: r[VendorsCols.defaultCategoryId] as String?,
    isActive: r[VendorsCols.isActive] == null || _bool(r[VendorsCols.isActive]),
  );

  Future<void> saveVendor(Vendor v) => db.writeTransaction((DbTransaction tx) async {
    final DbRow row = <String, Object?>{
      VendorsCols.name: v.name.trim(),
      VendorsCols.kind: v.kind.wire,
      VendorsCols.phone: _clean(v.phone),
      VendorsCols.phone2: _clean(v.phone2),
      VendorsCols.address: _clean(v.address),
      VendorsCols.taxNo: _clean(v.taxNo),
      VendorsCols.notes: _clean(v.notes),
      VendorsCols.defaultCategoryId: v.defaultCategoryId,
      VendorsCols.isActive: v.isActive ? 1 : 0,
    };
    final DbRow? old = await tx.getOptional(
      'SELECT id FROM ${Tables.vendors} WHERE id = ?',
      <Object?>[v.id],
    );
    if (old == null) {
      await tx.insert(Tables.vendors, <String, Object?>{'id': v.id, ...row});
    } else {
      await tx.update(Tables.vendors, v.id, row);
    }
  });

  /// What each vendor was billed, was paid and sold for cash: one row per vendor that has any money.
  Stream<Map<String, VendorTotals>> watchTotals() => db
      .watch(
        'SELECT v.id, '
        'COALESCE((SELECT SUM(b.amount_minor) FROM ${Tables.vendorBills} b WHERE b.vendor_id = v.id), 0) AS billed, '
        'COALESCE((SELECT SUM(e.amount_minor) FROM ${Tables.expenses} e WHERE e.vendor_id = v.id '
        'AND e.pays_vendor = 1), 0) AS paid, '
        'COALESCE((SELECT SUM(e.amount_minor) FROM ${Tables.expenses} e WHERE e.vendor_id = v.id '
        'AND COALESCE(e.pays_vendor, 0) = 0), 0) AS bought, '
        '(SELECT MAX(b.billed_on) FROM ${Tables.vendorBills} b WHERE b.vendor_id = v.id) AS last_bill, '
        '(SELECT MAX(e.spent_at) FROM ${Tables.expenses} e WHERE e.vendor_id = v.id) AS last_paid '
        'FROM ${Tables.vendors} v WHERE v.${CommonCols.deletedAt} IS NULL',
      )
      .map((List<DbRow> rows) {
        final Map<String, VendorTotals> out = <String, VendorTotals>{};
        for (final DbRow r in rows) {
          final String? a = r['last_bill'] as String?;
          final String? b = r['last_paid'] as String?;
          out[r['id']! as String] = VendorTotals(
            billedMinor: (r['billed'] as num?)?.toInt() ?? 0,
            paidMinor: (r['paid'] as num?)?.toInt() ?? 0,
            boughtMinor: (r['bought'] as num?)?.toInt() ?? 0,
            lastOn: a == null ? b : (b == null || a.compareTo(b) >= 0 ? a : b),
          );
        }
        return out;
      });

  // ---- bills --------------------------------------------------------------------------------

  Stream<List<VendorBill>> watchBills(String vendorId) => db
      .watch(
        "SELECT b.*, (CASE WHEN COALESCE(m.is_system, 0) = 1 THEN '${SystemMember.nameMarker}' "
        'ELSE m.display_name END) AS by_name, '
        '(SELECT r.id FROM ${Tables.vendorBills} r WHERE r.reverses_bill_id = b.id LIMIT 1) AS reversed_by, '
        '(SELECT COUNT(*) FROM ${Tables.uploadQueue} q WHERE q.entity_id = b.id) AS photo_waiting '
        'FROM ${Tables.vendorBills} b LEFT JOIN ${Tables.members} m ON m.id = b.created_by '
        'WHERE b.vendor_id = ? ORDER BY b.billed_on, b.created_at',
        parameters: <Object?>[vendorId],
      )
      .map((List<DbRow> rows) => rows.map(_bill).toList());

  static VendorBill _bill(DbRow r) => VendorBill(
    id: r['id']! as String,
    vendorId: (r[VendorBillsCols.vendorId] as String?) ?? '',
    branchId: (r[VendorBillsCols.branchId] as String?) ?? '',
    amountMinor: (r[VendorBillsCols.amountMinor] as num?)?.toInt() ?? 0,
    billedOn: (r[VendorBillsCols.billedOn] as String?) ?? '',
    createdAt:
        DateTime.tryParse((r[CommonCols.createdAt] as String?) ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0),
    dueOn: r[VendorBillsCols.dueOn] as String?,
    reference: r[VendorBillsCols.reference] as String?,
    note: r[VendorBillsCols.note] as String?,
    categoryId: r[VendorBillsCols.categoryId] as String?,
    doctorId: r[VendorBillsCols.doctorId] as String?,
    contactId: r[VendorBillsCols.contactId] as String?,
    invoiceLineId: r[VendorBillsCols.invoiceLineId] as String?,
    photoPath: r[VendorBillsCols.photoPath] as String?,
    photoWaiting: ((r['photo_waiting'] as num?) ?? 0) > 0,
    reversesBillId: r[VendorBillsCols.reversesBillId] as String?,
    reason: r[VendorBillsCols.reason] as String?,
    reversedBy: r['reversed_by'] as String?,
    createdBy: r[CommonCols.createdBy] as String?,
    createdByName: (r['by_name'] as String?) ?? '',
  );

  /// The expenses that name [vendorId]: payments against the account and cash purchases.
  Stream<List<VendorPayment>> watchPayments(String vendorId) => db
      .watch(
        'SELECT e.id, e.amount_minor, e.spent_at, e.created_at, e.pays_vendor, e.reference, e.note, '
        'e.reason, e.photo_path, e.reverses_expense_id, a.name_i18n AS account_name, a.kind AS account_kind, '
        'dev.name AS device_name, '
        '(SELECT COUNT(*) FROM ${Tables.expenseAttachments} x WHERE x.expense_id = e.id) AS attached '
        'FROM ${Tables.expenses} e LEFT JOIN ${Tables.cashAccounts} a ON a.id = e.account_id '
        'LEFT JOIN ${Tables.devices} dev ON dev.id = a.device_id '
        'WHERE e.vendor_id = ? ORDER BY e.spent_at, e.created_at',
        parameters: <Object?>[vendorId],
      )
      .map(
        (List<DbRow> rows) => <VendorPayment>[
          for (final DbRow r in rows)
            VendorPayment(
              id: r['id']! as String,
              vendorId: vendorId,
              amountMinor: (r['amount_minor'] as num?)?.toInt() ?? 0,
              spentAt: (r['spent_at'] as String?) ?? '',
              createdAt:
                  DateTime.tryParse((r['created_at'] as String?) ?? '') ??
                  DateTime.fromMillisecondsSinceEpoch(0),
              paysBalance: _bool(r['pays_vendor']),
              accountName: _accountName(r),
              reference: r['reference'] as String?,
              note: r['reverses_expense_id'] == null
                  ? r['note'] as String?
                  : r['reason'] as String?,
              hasPhoto: r['photo_path'] != null || ((r['attached'] as num?) ?? 0) > 0,
              isReversal: r['reverses_expense_id'] != null,
            ),
        ],
      );

  static String _accountName(DbRow r) {
    final Object? raw = r['account_name'];
    if (raw is String && raw.isNotEmpty) {
      try {
        final Object? j = jsonDecode(raw);
        if (j is Map<String, dynamic>) {
          final String name = (j['ar'] as String?) ?? (j['en'] as String?) ?? '';
          if (name.isNotEmpty) {
            return name;
          }
        }
      } on FormatException {
        // falls back to the PC's name
      }
    }
    final String device = (r['device_name'] as String?) ?? '';
    if (device.isNotEmpty) {
      return device;
    }
    // No name of its own: the kind stands in, translated where it is shown (QA fix B, F21).
    final String kind = (r['account_kind'] as String?) ?? '';
    return kind.isEmpty ? '' : '${VendorPayment.kindMarker}$kind';
  }

  /// Inserts one bill on account (never updated afterwards). A lab bill linked to a patient's service
  /// corrects the doctor's share on the bill's day, like a paid lab expense (specs/015 T028).
  Future<String> insertBill({
    required String id,
    required String vendorId,
    required String branchId,
    required int amountMinor,
    required String currency,
    required String billedOn,
    String? dueOn,
    String? reference,
    String? note,
    String? categoryId,
    String? doctorId,
    String? contactId,
    String? invoiceLineId,
    String? photoPath,
    String? photoLocalPath,
    String? reversesBillId,
    String? reason,
  }) => db.writeTransaction((DbTransaction tx) async {
    final String saved = await tx.insert(Tables.vendorBills, <String, Object?>{
      'id': id,
      VendorBillsCols.vendorId: vendorId,
      VendorBillsCols.branchId: branchId,
      VendorBillsCols.amountMinor: amountMinor,
      VendorBillsCols.currency: currency,
      VendorBillsCols.billedOn: billedOn,
      VendorBillsCols.dueOn: dueOn,
      VendorBillsCols.reference: _clean(reference),
      VendorBillsCols.note: _clean(note),
      VendorBillsCols.categoryId: categoryId,
      VendorBillsCols.doctorId: doctorId,
      VendorBillsCols.contactId: contactId,
      VendorBillsCols.invoiceLineId: invoiceLineId,
      VendorBillsCols.photoPath: photoPath,
      VendorBillsCols.reversesBillId: reversesBillId,
      VendorBillsCols.reason: _clean(reason),
    });
    if (photoPath != null && photoLocalPath != null) {
      final DbRow? stamp = await tx.getOptional(
        'SELECT ${CommonCols.createdAt} AS at FROM ${Tables.vendorBills} WHERE id = ?',
        <Object?>[saved],
      );
      await UploadQueue.enqueueIn(
        tx,
        path: photoPath,
        localPath: photoLocalPath,
        entity: Tables.vendorBills,
        entityId: saved,
        now: (stamp?['at'] as String?) ?? billedOn,
      );
    }
    final EarningsHook hook = EarningsHook(orgId: identity.orgId);
    if (invoiceLineId != null && amountMinor > 0) {
      await hook.afterLabBill(
        tx,
        expenseId: saved,
        lineId: invoiceLineId,
        amountMinor: amountMinor,
        spentOn: billedOn,
      );
    }
    if (reversesBillId != null) {
      await hook.afterLabBillReversed(
        tx,
        reversalId: saved,
        originalId: reversesBillId,
        on: billedOn,
      );
    }
    return saved;
  });

  /// The patient and doctor of an invoice line (a lab case), to keep beside the bill.
  Future<({String? contactId, String? doctorId})> lineParties(String lineId) async {
    final DbRow? r = await db.getOptional(
      'SELECT i.contact_id, COALESCE(l.doctor_id, i.doctor_id) AS doctor_id '
      'FROM ${Tables.invoiceLines} l JOIN ${Tables.invoices} i ON i.id = l.invoice_id WHERE l.id = ?',
      <Object?>[lineId],
    );
    return (contactId: r?['contact_id'] as String?, doctorId: r?['doctor_id'] as String?);
  }

  Future<String> currency() async =>
      ((await db.getOptional('SELECT currency FROM ${Tables.organizations} LIMIT 1'))?['currency']
          as String?) ??
      'EGP';

  /// The clinic's and this PC's branch names, for the printed statement.
  Future<({String clinic, String branch})> header() async {
    final DbRow? o = await db.getOptional('SELECT name FROM ${Tables.organizations} LIMIT 1');
    final DbRow? b = await db.getOptional(
      'SELECT name FROM ${Tables.branches} WHERE id = ?',
      <Object?>[identity.branchId],
    );
    return (clinic: (o?['name'] as String?) ?? '', branch: (b?['name'] as String?) ?? '');
  }
}
