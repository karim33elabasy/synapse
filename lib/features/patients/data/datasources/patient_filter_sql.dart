import 'package:synapse/core/db/cols/billing_cols.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/cols/treatment_plan_cols.dart';
import 'package:synapse/core/db/cols/visits_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/patients/data/datasources/contact_roots_sql.dart';
import 'package:synapse/features/patients/data/datasources/patient_search_sql.dart';
import 'package:synapse/features/patients/domain/entities/alert_kind.dart';
import 'package:synapse/features/patients/domain/entities/patient_filter.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';
import 'package:synapse/features/tags/data/tags_sql.dart';

/// One built statement and its bound values, in order.
class BuiltQuery {
  const BuiltQuery(this.sql, this.params);

  final String sql;
  final List<Object?> params;
}

/// The filtered patient list as one SQL statement. Values are always bound; only fixed
/// fragments of this file are put together. Visit, booking and money summaries are computed
/// only when a filter or the order needs them, each in one pass over its table, and the
/// activity of a merged-away patient counts for the patient it was merged into.
///
/// Every row carries `total` (all matches, before the page limit) through a window count.
abstract class PatientFilterSql {
  static const String _c = 'c';

  /// Merged-away patient id -> the patient it finally went into (chains up to the server's cap).
  static const String _mergeRoots =
      'mr0(cid, rid, hops) AS ('
      'SELECT ${CommonCols.id}, ${ContactsCols.mergedIntoId}, 1 FROM ${Tables.contacts} '
      'WHERE ${ContactsCols.mergedIntoId} IS NOT NULL '
      'UNION ALL '
      'SELECT mr0.cid, p.${ContactsCols.mergedIntoId}, mr0.hops + 1 FROM mr0 '
      'JOIN ${Tables.contacts} p ON p.${CommonCols.id} = mr0.rid '
      'WHERE p.${ContactsCols.mergedIntoId} IS NOT NULL AND mr0.hops < ${ContactRoot.maxHops}), '
      'mr(cid, rid) AS MATERIALIZED (SELECT cid, rid FROM mr0 r WHERE NOT EXISTS ('
      'SELECT 1 FROM ${Tables.contacts} p WHERE p.${CommonCols.id} = r.rid '
      'AND p.${ContactsCols.mergedIntoId} IS NOT NULL))';

  static String _root(String alias, String col) => 'COALESCE(mr.rid, $alias.$col)';

  /// Visit rows of the summary: (patient, visit time as normalised UTC text, 1, 0).
  static const String _visitRows =
      'SELECT COALESCE(mr.rid, v.${VisitsCols.contactId}), datetime(v.${VisitsCols.visitedAt}), 1, 0 '
      'FROM ${Tables.visits} v LEFT JOIN mr ON mr.cid = v.${VisitsCols.contactId} '
      'WHERE v.${CommonCols.deletedAt} IS NULL AND v.${VisitsCols.contactId} IS NOT NULL';

  /// Money rows of the summary, the same formula as the patient's balance: kept invoices minus
  /// payments (refunds are negative payments).
  static const String _moneyRows =
      'SELECT COALESCE(mr.rid, i.${InvoicesCols.contactId}), NULL, 0, i.${InvoicesCols.totalMinor} '
      'FROM ${Tables.invoices} i LEFT JOIN mr ON mr.cid = i.${InvoicesCols.contactId} '
      'WHERE i.${InvoicesCols.contactId} IS NOT NULL AND NOT EXISTS ('
      'SELECT 1 FROM ${Tables.invoiceVoids} vd WHERE vd.${InvoiceVoidsCols.invoiceId} = i.${CommonCols.id}) '
      'UNION ALL '
      'SELECT COALESCE(mr.rid, p.${PaymentsCols.contactId}), NULL, 0, -p.${PaymentsCols.amountMinor} '
      'FROM ${Tables.payments} p LEFT JOIN mr ON mr.cid = p.${PaymentsCols.contactId} '
      'WHERE p.${PaymentsCols.contactId} IS NOT NULL';

  /// One row per patient: last visit, number of visits, balance. Seeded with every patient so a
  /// patient with no activity still has a row; the list is then read from this summary (driving
  /// the join from it is what keeps 20,000 patients fast: SQLite will not index a CTE it joins to).
  static String _summary({required bool visits, required bool money}) =>
      's(cid, last_at, n, owed) AS MATERIALIZED (SELECT cid, MAX(at), SUM(n), SUM(x) FROM ('
      'SELECT ${CommonCols.id} AS cid, NULL AS at, 0 AS n, 0 AS x FROM ${Tables.contacts}'
      '${visits ? ' UNION ALL $_visitRows' : ''}'
      '${money ? ' UNION ALL $_moneyRows' : ''}'
      ') GROUP BY cid)';

  static String _dateText(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// The UTC instant a local business day starts, as `YYYY-MM-DD HH:MM:SS` (SQLite datetime form).
  static String _dayStartUtc(DateTime day) {
    final DateTime u = DateTime(day.year, day.month, day.day).toUtc();
    return '${_dateText(u)} ${u.hour.toString().padLeft(2, '0')}:'
        '${u.minute.toString().padLeft(2, '0')}:${u.second.toString().padLeft(2, '0')}';
  }

  static DateTime _nextDay(DateTime d) => DateTime(d.year, d.month, d.day + 1);

  /// Birth date of someone who turns [years] on [today].
  static String _yearsAgo(DateTime today, int years) =>
      _dateText(DateTime(today.year - years, today.month, today.day));

  /// The list page, each row with `total`, and `last_visit_at` / `owed` when computed.
  /// [normalizedQuery] is the normalised search text ('' = none); [today] is the local date and
  /// [now] the instant (temporary tags past their end no longer count).
  static BuiltQuery build({
    required PatientFilter filter,
    required String normalizedQuery,
    required PatientSort sort,
    required int limit,
    required DateTime today,
    DateTime? now,
  }) {
    final List<String> where = <String>[
      '$_c.${CommonCols.deletedAt} IS NULL',
      '$_c.${ContactsCols.mergedIntoId} IS NULL',
    ];
    final List<Object?> params = <Object?>[];
    final bool needVisits = filter.usesVisitStats || sort == PatientSort.lastVisit;
    final bool needBalance = filter.usesBalance || sort == PatientSort.balance;
    bool needRoots = needVisits || needBalance;

    // ── Search text ──
    final PatientSearchSql search = PatientSearchSql(normalizedQuery);
    if (!search.isEmpty) {
      where.add(search.where(_c));
      params.addAll(search.whereParams);
    }

    // ── Who they are ──
    if (filter.gender != null) {
      where.add('$_c.${ContactsCols.gender} = ?');
      params.add(filter.gender);
    }
    if (filter.ageFrom != null || filter.ageTo != null) {
      final String bd = 'substr($_c.${ContactsCols.birthDate}, 1, 10)';
      where.add('$_c.${ContactsCols.birthDate} IS NOT NULL');
      if (filter.ageFrom != null) {
        where.add('$bd <= ?');
        params.add(_yearsAgo(today, filter.ageFrom!));
      }
      if (filter.ageTo != null) {
        where.add('$bd > ?');
        params.add(_yearsAgo(today, filter.ageTo! + 1));
      }
      if (!filter.includeEstimatedAge) {
        where.add('COALESCE($_c.${ContactsCols.birthDateIsEstimate}, 0) = 0');
      }
    }
    if (filter.area != null) {
      where.add('TRIM($_c.${ContactsCols.area}) = ? COLLATE NOCASE');
      params.add(filter.area!.trim());
    }
    if (filter.source != null) {
      where.add('$_c.${ContactsCols.source} = ?');
      params.add(filter.source);
    }
    if (filter.firstBranchId != null) {
      where.add('$_c.${ContactsCols.firstBranchId} = ?');
      params.add(filter.firstBranchId);
    }
    // Tags: chained EXISTS / NOT EXISTS on `contact_tags (tag_id, contact_id)`, computed tags
    // by their own conditions (specs/016 US3).
    for (final SqlPart p in TagFilterSql.conditions(
      filter.tags,
      c: _c,
      now: now ?? DateTime.utc(today.year, today.month, today.day),
    )) {
      where.add(p.sql);
      params.addAll(p.params);
    }
    if (filter.alertKinds.isNotEmpty) {
      final List<AlertKind> kinds = filter.alertKinds.toList()
        ..sort((AlertKind a, AlertKind b) => a.index.compareTo(b.index));
      where.add(
        '(${List<String>.filled(kinds.length, '$_c.${ContactsCols.alertKinds} LIKE ?').join(' OR ')})',
      );
      params.addAll(kinds.map((AlertKind k) => '%"${k.value}"%'));
    }
    final String? payer = filter.payerId;
    if (payer == PatientFilter.anyPayer) {
      where.add("COALESCE($_c.${ContactsCols.payerId}, '') != ''");
    } else if (payer == PatientFilter.noPayer) {
      where.add("COALESCE($_c.${ContactsCols.payerId}, '') = ''");
    } else if (payer != null) {
      where.add('$_c.${ContactsCols.payerId} = ?');
      params.add(payer);
    }
    if (filter.leadsOnly) {
      where.add("$_c.${ContactsCols.lifecycle} = 'lead'");
    }
    if (filter.plan == PlanFilter.proposed) {
      where.add(
        'EXISTS (SELECT 1 FROM ${Tables.treatmentPlans} tp WHERE tp.${TreatmentPlansCols.contactId} = '
        "$_c.${CommonCols.id} AND tp.${CommonCols.deletedAt} IS NULL AND tp.${TreatmentPlansCols.status} = 'proposed')",
      );
    } else if (filter.plan == PlanFilter.unfinished) {
      where.add(
        'EXISTS (SELECT 1 FROM ${Tables.treatmentPlans} tp WHERE tp.${TreatmentPlansCols.contactId} = '
        "$_c.${CommonCols.id} AND tp.${CommonCols.deletedAt} IS NULL AND tp.${TreatmentPlansCols.status} = 'accepted' "
        'AND EXISTS (SELECT 1 FROM ${Tables.treatmentPlanItems} ti WHERE ti.${TreatmentPlanItemsCols.planId} = '
        "tp.${CommonCols.id} AND ti.${CommonCols.deletedAt} IS NULL AND ti.${TreatmentPlanItemsCols.status} = 'planned'))",
      );
    }
    if (filter.stages.isNotEmpty) {
      // A row synced before the server worked its stage out reads from its lifecycle (PersonStage.fromRow).
      final List<PersonStage> stages = filter.stages.toList()
        ..sort((PersonStage a, PersonStage b) => a.index.compareTo(b.index));
      where.add(
        "COALESCE($_c.${ContactsCols.stage}, CASE $_c.${ContactsCols.lifecycle} WHEN 'lead' THEN 'new' "
        "WHEN 'merged' THEN 'archived' WHEN 'archived' THEN 'archived' ELSE 'patient' END) "
        'IN (${List<String>.filled(stages.length, '?').join(', ')})',
      );
      params.addAll(stages.map((PersonStage s) => s.value));
    }
    if (filter.incompleteOnly) {
      where.add('$_c.${ContactsCols.needsCompletion} = 1');
    }
    if (filter.registeredFrom != null) {
      where.add('datetime($_c.${CommonCols.createdAt}) >= ?');
      params.add(_dayStartUtc(filter.registeredFrom!));
    }
    if (filter.registeredTo != null) {
      where.add('datetime($_c.${CommonCols.createdAt}) < ?');
      params.add(_dayStartUtc(_nextDay(filter.registeredTo!)));
    }

    // ── Visits ──
    if (filter.lastVisitFrom != null) {
      where.add('s.last_at >= ?');
      params.add(_dayStartUtc(filter.lastVisitFrom!));
    }
    if (filter.lastVisitTo != null) {
      where.add('s.last_at < ?');
      params.add(_dayStartUtc(_nextDay(filter.lastVisitTo!)));
    }
    if (filter.notSeenMonths != null) {
      where.add('s.last_at IS NOT NULL AND s.last_at < ?');
      params.add(
        _dayStartUtc(DateTime(today.year, today.month - filter.notSeenMonths!, today.day)),
      );
    }
    if (filter.minVisits != null) {
      where.add('s.n >= ?');
      params.add(filter.minVisits);
    }
    String visitsWhere(String cond) {
      needRoots = true;
      return '$_c.${CommonCols.id} IN (SELECT ${_root('v', VisitsCols.contactId)} '
          'FROM ${Tables.visits} v LEFT JOIN mr ON mr.cid = v.${VisitsCols.contactId} '
          'WHERE v.${CommonCols.deletedAt} IS NULL AND $cond)';
    }

    if (filter.doctorId != null) {
      where.add(visitsWhere('v.${VisitsCols.doctorId} = ?'));
      params.add(filter.doctorId);
    }
    if (filter.departmentId != null) {
      where.add(visitsWhere('v.${VisitsCols.departmentId} = ?'));
      params.add(filter.departmentId);
    }
    if (filter.diagnosisId != null) {
      where.add(
        visitsWhere(
          'v.${CommonCols.id} IN (SELECT vi.${VisitItemsCols.visitId} FROM ${Tables.visitItems} vi '
          "WHERE vi.${VisitItemsCols.kind} = 'diagnosis' AND vi.${CommonCols.deletedAt} IS NULL "
          'AND vi.${VisitItemsCols.itemId} = ?)',
        ),
      );
      params.add(filter.diagnosisId);
    }

    // ── Bookings ──
    String bookingsIn(String cond, {String tail = ''}) {
      needRoots = true;
      return '(SELECT ${_root('a', AppointmentsCols.contactId)} '
          'FROM ${Tables.appointments} a LEFT JOIN mr ON mr.cid = a.${AppointmentsCols.contactId} '
          'WHERE a.${CommonCols.deletedAt} IS NULL AND a.${AppointmentsCols.contactId} IS NOT NULL '
          'AND $cond$tail)';
    }

    if (filter.booking != null) {
      final String upcoming = bookingsIn(
        "a.${AppointmentsCols.status} IN ('booked', 'confirmed') AND a.${AppointmentsCols.date} >= ?",
      );
      where.add(
        filter.booking == BookingFilter.hasUpcoming
            ? '$_c.${CommonCols.id} IN $upcoming'
            : '$_c.${CommonCols.id} NOT IN $upcoming',
      );
      params.add(_dateText(today));
    }
    if (filter.minNoShows != null) {
      where.add(
        '$_c.${CommonCols.id} IN ${bookingsIn("a.${AppointmentsCols.status} = 'no_show'", tail: ' GROUP BY 1 HAVING COUNT(*) >= ?')}',
      );
      params.add(filter.minNoShows);
    }

    // ── Money ──
    if (filter.money == MoneyFilter.owes) {
      where.add('s.owed > ?');
      params.add(filter.owesMoreThanMinor ?? 0);
    } else if (filter.money == MoneyFilter.credit) {
      where.add('s.owed < 0');
    }

    // ── Statement ──
    final bool needSummary = needVisits || needBalance;
    final List<String> ctes = <String>[
      if (needRoots) _mergeRoots,
      if (needSummary) _summary(visits: needVisits, money: needBalance),
    ];
    final StringBuffer sql = StringBuffer();
    if (ctes.isNotEmpty) {
      sql.write('WITH RECURSIVE ${ctes.join(', ')} ');
    }
    sql.write(
      'SELECT $_c.${CommonCols.id}, $_c.${ContactsCols.code}, $_c.${ContactsCols.fullName}, '
      '$_c.${ContactsCols.phoneE164}, $_c.${ContactsCols.birthDate}, $_c.${ContactsCols.alertKinds}, '
      '$_c.${ContactsCols.temperature}, $_c.${ContactsCols.lifecycle}, $_c.${ContactsCols.stage}, '
      '$_c.${ContactsCols.phoneRelation}, $_c.${CommonCols.updatedAt}, '
      'COUNT(*) OVER () AS total',
    );
    if (needVisits) {
      sql.write(', s.last_at AS last_visit_at');
    }
    if (needBalance) {
      sql.write(', s.owed AS owed');
    }
    // CROSS JOIN keeps the summary as the outer loop; each patient is then found by its id.
    sql.write(
      needSummary
          ? ' FROM s CROSS JOIN ${Tables.contacts} $_c ON $_c.${CommonCols.id} = s.cid'
          : ' FROM ${Tables.contacts} $_c',
    );
    sql.write(' WHERE ${where.join(' AND ')} ORDER BY ');
    switch (sort) {
      case PatientSort.recent:
        if (!search.isEmpty) {
          sql.write('${search.rank(_c)}, ');
          params.addAll(search.rankParams);
        }
        sql.write('$_c.${CommonCols.updatedAt} DESC');
      case PatientSort.name:
        sql.write('$_c.${ContactsCols.fullName} COLLATE NOCASE, $_c.${CommonCols.id}');
      case PatientSort.newest:
        sql.write('$_c.${CommonCols.createdAt} DESC');
      case PatientSort.lastVisit:
        sql.write('s.last_at IS NULL, s.last_at DESC, $_c.${CommonCols.updatedAt} DESC');
      case PatientSort.balance:
        sql.write('s.owed DESC, $_c.${CommonCols.updatedAt} DESC');
      case PatientSort.hottest:
        sql.write(
          "CASE $_c.${ContactsCols.temperature} WHEN 'hot' THEN 0 WHEN 'warm' THEN 1 "
          "WHEN 'cold' THEN 2 WHEN 'not_yet' THEN 3 WHEN 'not_interested' THEN 4 "
          "WHEN 'unreachable' THEN 5 ELSE 6 END, $_c.${CommonCols.updatedAt} DESC",
        );
    }
    sql.write(' LIMIT ?');
    params.add(limit);
    return BuiltQuery(sql.toString(), params);
  }
}
