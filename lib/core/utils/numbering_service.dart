import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/billing_cols.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/cols/local_counters_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/money_number.dart';

/// Patient number format: branch code, device code, 6-digit serial (`LOC-A-000001`).
abstract class PatientCodeFormat {
  static String prefix(String branchCode, String deviceCode) => '$branchCode-$deviceCode-';

  static String format(String branchCode, String deviceCode, int serial) {
    return '${prefix(branchCode, deviceCode)}${serial.toString().padLeft(6, '0')}';
  }

  /// The serial of [code], or null when it does not belong to this branch and device.
  static int? parseSerial(String code, String branchCode, String deviceCode) {
    final String p = prefix(branchCode, deviceCode);
    if (!code.startsWith(p)) {
      return null;
    }
    return int.tryParse(code.substring(p.length));
  }
}

/// Issues numbers on the device. A number is taken inside the same transaction as the
/// row that uses it, so a failed save never burns or repeats a number.
class NumberingService {
  const NumberingService({required this.db, required this.identity});

  final AppDatabase db;
  final CurrentIdentity identity;

  String get _counterId => 'contact:${identity.branchCode}-${identity.deviceCode}';

  Future<String> nextPatientCode(DbTransaction tx) async {
    final DbRow? row = await tx.getOptional(
      'SELECT ${LocalCountersCols.value} FROM ${Tables.localCounters} WHERE ${CommonCols.id} = ?',
      <Object?>[_counterId],
    );
    final int next = ((row?[LocalCountersCols.value] as int?) ?? 0) + 1;
    await _write(tx, next, _counterId);
    return PatientCodeFormat.format(identity.branchCode, identity.deviceCode, next);
  }

  /// Run at start: raises the counter to the highest serial already used, so a lost
  /// counter can never reissue a number.
  Future<void> reconcile() async {
    try {
      // On an unregistered PC (or before a member unlocks) there is no device code yet; the
      // check runs again when somebody unlocks.
      identity.deviceCode;
    } on NoActiveMemberException {
      return;
    }
    await db.writeTransaction((DbTransaction tx) async {
      final String prefix = PatientCodeFormat.prefix(identity.branchCode, identity.deviceCode);
      final DbRow? max = await tx.getOptional(
        'SELECT MAX(${ContactsCols.code}) AS m FROM ${Tables.contacts} '
        'WHERE ${ContactsCols.code} LIKE ?',
        <Object?>['$prefix%'],
      );
      final String? code = max?['m'] as String?;
      final int used = code == null
          ? 0
          : (PatientCodeFormat.parseSerial(code, identity.branchCode, identity.deviceCode) ?? 0);
      final DbRow? row = await tx.getOptional(
        'SELECT ${LocalCountersCols.value} FROM ${Tables.localCounters} WHERE ${CommonCols.id} = ?',
        <Object?>[_counterId],
      );
      final int current = (row?[LocalCountersCols.value] as int?) ?? 0;
      if (used > current) {
        await _write(tx, used, _counterId);
      }
    });
  }

  String _moneyCounterId(String kind) =>
      '${kind == 'I' ? 'invoice' : 'receipt'}:${identity.branchCode}-${identity.deviceCode}';

  /// The next invoice number of this PC (`CAI-A-I000123`), taken inside the transaction that writes
  /// the invoice, so a failed save never burns or repeats a number (specs/005 research R3).
  Future<String> nextInvoiceNumber(DbTransaction tx) async {
    final String id = _moneyCounterId('I');
    final int next = await _read(tx, id) + 1;
    await _write(tx, next, id);
    return MoneyNumber.invoice(identity.branchCode, identity.deviceCode, next);
  }

  /// The next receipt number; one receipt number covers every payment row saved together.
  Future<String> nextReceiptNumber(DbTransaction tx) async {
    final String id = _moneyCounterId('R');
    final int next = await _read(tx, id) + 1;
    await _write(tx, next, id);
    return MoneyNumber.receipt(identity.branchCode, identity.deviceCode, next);
  }

  /// Raises both money counters to the highest serial this PC already used.
  Future<void> reconcileMoney() async {
    try {
      identity.deviceCode;
    } on NoActiveMemberException {
      return;
    }
    await db.writeTransaction((DbTransaction tx) async {
      await _raiseMoney(tx, 'I', Tables.invoices, InvoicesCols.number);
      await _raiseMoney(tx, 'R', Tables.payments, PaymentsCols.receiptNo);
    });
  }

  Future<void> _raiseMoney(DbTransaction tx, String kind, String table, String column) async {
    final String prefix = MoneyNumber.prefix(identity.branchCode, identity.deviceCode, kind);
    final DbRow? max = await tx.getOptional(
      'SELECT MAX($column) AS m FROM $table WHERE $column LIKE ?',
      <Object?>['$prefix%'],
    );
    final String? number = max?['m'] as String?;
    final int used = number == null
        ? 0
        : (MoneyNumber.parseSerial(number, identity.branchCode, identity.deviceCode, kind) ?? 0);
    final String id = _moneyCounterId(kind);
    if (used > await _read(tx, id)) {
      await _write(tx, used, id);
    }
  }

  String _ticketCounterId(String date) => 'ticket:${identity.deviceCode}:$date';

  /// The next ticket serial of this PC for the clinic day [date] (`YYYY-MM-DD`), taken inside the
  /// transaction that writes the ticket (specs/004 research R4).
  Future<int> nextTicketSerial(DbTransaction tx, String date) async {
    final String id = _ticketCounterId(date);
    final int next = await _read(tx, id) + 1;
    await _write(tx, next, id);
    return next;
  }

  /// Raises today's ticket counter to the highest serial this PC already used, so a lost counter
  /// never gives a number twice.
  Future<void> reconcileTickets(String date) async {
    try {
      identity.deviceCode;
    } on NoActiveMemberException {
      return;
    }
    await db.writeTransaction((DbTransaction tx) async {
      final String prefix = '${identity.deviceCode}-';
      final DbRow? max = await tx.getOptional(
        'SELECT MAX(CAST(substr(${QueueTicketsCols.ticketNo}, ?) AS INTEGER)) AS m '
        'FROM ${Tables.queueTickets} WHERE ${QueueTicketsCols.date} = ? '
        'AND ${QueueTicketsCols.ticketNo} LIKE ?',
        <Object?>[prefix.length + 1, date, '$prefix%'],
      );
      final int used = (max?['m'] as int?) ?? 0;
      final String id = _ticketCounterId(date);
      if (used > await _read(tx, id)) {
        await _write(tx, used, id);
      }
    });
  }

  Future<int> _read(DbTransaction tx, String id) async {
    final DbRow? row = await tx.getOptional(
      'SELECT ${LocalCountersCols.value} FROM ${Tables.localCounters} WHERE ${CommonCols.id} = ?',
      <Object?>[id],
    );
    return (row?[LocalCountersCols.value] as int?) ?? 0;
  }

  Future<void> _write(DbTransaction tx, int value, String id) async {
    await tx.executeLocal(
      'DELETE FROM ${Tables.localCounters} WHERE ${CommonCols.id} = ?',
      <Object?>[id],
    );
    await tx.executeLocal(
      'INSERT INTO ${Tables.localCounters} (${CommonCols.id}, ${LocalCountersCols.value}) VALUES (?, ?)',
      <Object?>[id, value],
    );
  }
}
