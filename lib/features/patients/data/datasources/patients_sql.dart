import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/cols/events_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/patients/data/datasources/contact_roots_sql.dart';
import 'package:synapse/features/patients/data/datasources/patient_search_sql.dart';

/// SQL of the patients feature. Always bound parameters; never string-built values.
abstract class PatientsSql {
  static const String _summaryCols =
      '${CommonCols.id}, ${ContactsCols.code}, '
      '${ContactsCols.fullName}, ${ContactsCols.phoneE164}, ${ContactsCols.birthDate}, '
      '${ContactsCols.alertKinds}, ${ContactsCols.temperature}, ${ContactsCols.lifecycle}, '
      '${ContactsCols.stage}, ${ContactsCols.phoneRelation}, ${CommonCols.updatedAt}';

  static const String _alive = '${CommonCols.deletedAt} IS NULL';

  /// Most recently changed first. Parameters: limit.
  static const String recent =
      'SELECT $_summaryCols FROM ${Tables.contacts} WHERE $_alive '
      'AND ${ContactsCols.mergedIntoId} IS NULL '
      'ORDER BY ${CommonCols.updatedAt} DESC LIMIT ?';

  /// Ranked search on the normalised column: every word typed must be found (any order); the text
  /// starting with the first word comes first, then a word starting with it; ties by most recently
  /// changed. Merged-away rows are hidden, but their text still finds the record they went into.
  static String search(PatientSearchSql q) =>
      'SELECT $_summaryCols FROM ${Tables.contacts} '
      'WHERE $_alive AND ${ContactsCols.mergedIntoId} IS NULL AND ${q.where(Tables.contacts)} '
      'ORDER BY ${q.rank(Tables.contacts)}, ${CommonCols.updatedAt} DESC LIMIT ?';

  static List<Object?> searchParams(PatientSearchSql q, int limit) => <Object?>[
    ...q.whereParams,
    ...q.rankParams,
    limit,
  ];

  static const String byId =
      'SELECT * FROM ${Tables.contacts} WHERE ${CommonCols.id} = ? AND $_alive';

  /// Registered people on one phone. Leads are left out: a lead on the phone is linked instead of
  /// asked about (specs/016 US2).
  static const String byPhone =
      'SELECT $_summaryCols FROM ${Tables.contacts} '
      'WHERE $_alive AND ${ContactsCols.mergedIntoId} IS NULL AND ${ContactsCols.phoneE164} = ? '
      "AND COALESCE(${ContactsCols.lifecycle}, '') != 'lead' "
      'ORDER BY ${CommonCols.createdAt}';

  /// Stored IDs are normalised on write, so plain equality finds duplicates.
  static const String byNationalId =
      'SELECT $_summaryCols FROM ${Tables.contacts} '
      'WHERE $_alive AND ${ContactsCols.mergedIntoId} IS NULL AND ${ContactsCols.nationalId} = ? '
      'ORDER BY ${CommonCols.createdAt}';

  static const String familyOf =
      'SELECT ${ContactsCols.familyId} FROM ${Tables.contacts} '
      'WHERE ${CommonCols.id} = ?';

  /// Other members of the family of patient ?1.
  static const String familyMembers =
      'SELECT $_summaryCols FROM ${Tables.contacts} '
      'WHERE $_alive AND ${ContactsCols.mergedIntoId} IS NULL AND ${CommonCols.id} != ? '
      'AND ${ContactsCols.familyId} IS NOT NULL '
      'AND ${ContactsCols.familyId} = '
      '(SELECT ${ContactsCols.familyId} FROM ${Tables.contacts} WHERE ${CommonCols.id} = ?) '
      'ORDER BY ${CommonCols.createdAt}';

  /// Everyone in the family of patient ?1 (the patient too), with role and what each owes.
  static const String familyBalances =
      'SELECT $_summaryCols, ${ContactsCols.familyRole}, '
      '(SELECT COALESCE(SUM(i.total_minor), 0) FROM ${Tables.invoices} i WHERE i.contact_id = ${Tables.contacts}.${CommonCols.id} '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} v WHERE v.invoice_id = i.id)) '
      '- (SELECT COALESCE(SUM(p.amount_minor), 0) FROM ${Tables.payments} p WHERE p.contact_id = ${Tables.contacts}.${CommonCols.id}) '
      'AS owed '
      'FROM ${Tables.contacts} '
      'WHERE $_alive AND ${ContactsCols.mergedIntoId} IS NULL '
      'AND ${ContactsCols.familyId} IS NOT NULL AND ${ContactsCols.familyId} = '
      '(SELECT ${ContactsCols.familyId} FROM ${Tables.contacts} WHERE ${CommonCols.id} = ?) '
      'ORDER BY ${CommonCols.createdAt}';

  static final String history =
      'SELECT e.*, ${SystemMember.nameSql('m')} AS actor_name FROM ${Tables.events} e '
      'LEFT JOIN ${Tables.members} m ON m.id = e.${EventsCols.actorMemberId} '
      'WHERE e.${EventsCols.contactId} IN (${ContactRoot.ids}) '
      'ORDER BY e.${EventsCols.occurredAt} DESC, e.${CommonCols.createdAt} DESC';
}
