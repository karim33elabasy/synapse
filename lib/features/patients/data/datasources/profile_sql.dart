import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/tables.dart';

/// SQL of the patient profile (alerts, payer, flags, consents). Bound parameters only.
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

  static const String flagById =
      'SELECT * FROM ${Tables.patientFlags} WHERE ${CommonCols.id} = ? AND $_alive';

  /// Every payer, retired ones too (Settings).
  static const String allPayers =
      'SELECT * FROM ${Tables.payers} WHERE $_alive ORDER BY ${PayersCols.isActive} DESC, '
      '${PayersCols.name}';

  /// Every flag, retired ones too (Settings).
  static const String allFlags =
      'SELECT * FROM ${Tables.patientFlags} WHERE $_alive '
      'ORDER BY ${PatientFlagsCols.isActive} DESC, ${PatientFlagsCols.sort}, '
      '${PatientFlagsCols.name}';

  /// Contacts using payer ?1.
  static const String payerUse =
      'SELECT COUNT(*) AS n FROM ${Tables.contacts} WHERE ${ContactsCols.payerId} = ? '
      'AND ${CommonCols.deletedAt} IS NULL';

  /// Live links to flag ?1.
  static const String flagUse =
      'SELECT COUNT(*) AS n FROM ${Tables.contactFlags} WHERE ${ContactFlagsCols.flagId} = ? '
      'AND ${CommonCols.deletedAt} IS NULL';

  /// Flags the clinic offers, in display order.
  static const String flagCatalogue =
      'SELECT * FROM ${Tables.patientFlags} WHERE $_alive AND ${PatientFlagsCols.isActive} = 1 '
      'ORDER BY ${PatientFlagsCols.sort}, ${PatientFlagsCols.name}';

  /// Live flag links of contact ?1.
  static const String flagsOf =
      'SELECT * FROM ${Tables.contactFlags} '
      'WHERE $_alive AND ${ContactFlagsCols.contactId} = ?';

  /// The link of flag ?2 on patient ?1, live one first. Looked up by the pair, not the id: a
  /// merge moves links to the survivor with their old ids.
  static const String flagLink =
      'SELECT * FROM ${Tables.contactFlags} WHERE ${ContactFlagsCols.contactId} = ? '
      'AND ${ContactFlagsCols.flagId} = ? ORDER BY ${CommonCols.deletedAt} IS NULL DESC LIMIT 1';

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
