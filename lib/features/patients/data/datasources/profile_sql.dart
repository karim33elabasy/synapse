import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/tables.dart';

/// SQL of the patient profile (alerts, payer, consents). Bound parameters only.
abstract class ProfileSql {
  static const String _alive = '${CommonCols.deletedAt} IS NULL';

  /// Live alerts of contact ?1, newest first.
  static const String alerts =
      'SELECT * FROM ${Tables.contactAlerts} '
      'WHERE $_alive AND ${ContactAlertsCols.contactId} = ? '
      'ORDER BY ${ContactAlertsCols.recordedAt} DESC';

  static const String alertById =
      'SELECT * FROM ${Tables.contactAlerts} WHERE ${CommonCols.id} = ?';

  /// Distinct live alert kinds of contact ?1 (feeds the denormalised `alert_kinds`).
  static const String alertKinds =
      'SELECT DISTINCT ${ContactAlertsCols.kind} AS kind FROM ${Tables.contactAlerts} '
      'WHERE $_alive AND ${ContactAlertsCols.contactId} = ? ORDER BY kind';

  /// The payer of contact ?1 (zero or one row).
  static const String payerOf =
      'SELECT p.* FROM ${Tables.payers} p '
      'JOIN ${Tables.contacts} c ON c.${ContactsCols.payerId} = p.${CommonCols.id} '
      'WHERE c.${CommonCols.id} = ? AND p.$_alive';

  static const String payers =
      'SELECT * FROM ${Tables.payers} WHERE $_alive AND ${PayersCols.isActive} = 1 '
      'ORDER BY ${PayersCols.name}';

  static const String payerById =
      'SELECT * FROM ${Tables.payers} WHERE ${CommonCols.id} = ? AND $_alive';

  /// Every payer, retired ones too (Settings).
  static const String allPayers =
      'SELECT * FROM ${Tables.payers} WHERE $_alive ORDER BY ${PayersCols.isActive} DESC, '
      '${PayersCols.name}';

  /// Contacts using payer ?1.
  static const String payerUse =
      'SELECT COUNT(*) AS n FROM ${Tables.contacts} WHERE ${ContactsCols.payerId} = ? '
      'AND ${CommonCols.deletedAt} IS NULL';

  /// A live, unmerged patient (a guardian link must point at one).
  static const String liveContact =
      'SELECT ${CommonCols.id} FROM ${Tables.contacts} WHERE ${CommonCols.id} = ? '
      'AND ${CommonCols.deletedAt} IS NULL AND ${ContactsCols.mergedIntoId} IS NULL';

  /// Consents are per address, shared by everyone on that number. Live consents on the
  /// phones and email of contact ?1.
  static const String consents =
      'SELECT * FROM ${Tables.channelConsents} WHERE $_alive AND ${ChannelConsentsCols.address} IN '
      '(SELECT ${ContactsCols.phoneE164} FROM ${Tables.contacts} WHERE ${CommonCols.id} = ? '
      'UNION SELECT ${ContactsCols.phone2} FROM ${Tables.contacts} WHERE ${CommonCols.id} = ? '
      'UNION SELECT ${ContactsCols.email} FROM ${Tables.contacts} WHERE ${CommonCols.id} = ?) '
      'ORDER BY ${ChannelConsentsCols.channel}';

  static const String consentById =
      'SELECT * FROM ${Tables.channelConsents} WHERE ${CommonCols.id} = ?';
}
