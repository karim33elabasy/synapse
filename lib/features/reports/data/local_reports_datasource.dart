import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/settings/data/device_settings_datasource.dart';
import 'package:synapse/core/strings/auth_strings.dart';
import 'package:synapse/core/strings/report_strings.dart';
import 'package:synapse/features/doctor_pay/domain/doctor_pay_repo.dart';
import 'package:synapse/features/reports/data/report_row_reader.dart';
import 'package:synapse/features/reports/data/reports_sql.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/domain/reports_repo.dart';

/// The reports' reads over the PC's synced tables (specs/015 T046). Read-only; the doctors' pay
/// rows come through the doctor pay repository, so statements and reports read the same rows.
class LocalReportsDatasource implements ReportSource {
  LocalReportsDatasource({required this.db, required this.pay, required this.settings});

  final AppDatabase db;
  final DoctorPayRepo pay;
  final LocalDeviceSettingsDatasource settings;

  static const String noticesKey = 'reports.notices_seen';

  /// Emits whenever a table the reports read changes.
  Stream<void> changes() => db.watch(ReportsSql.changes).map((_) {});

  @override
  Future<ReportNames> names() async {
    Future<Map<String, ReportLabel>> read(String sql, ReportLabel Function(DbRow r) label) async =>
        <String, ReportLabel>{
          for (final DbRow r in await db.getAll(sql)) r['id']! as String: label(r),
        };
    return ReportNames(
      branches: await read(
        'SELECT id, name FROM ${Tables.branches}',
        (DbRow r) => ReportLabel.text(Rows.s(r['name'])),
      ),
      doctors: await read(
        'SELECT id, name FROM ${Tables.doctors}',
        (DbRow r) => ReportLabel.text(Rows.s(r['name'])),
      ),
      methods: await read(
        'SELECT id, code, name_i18n FROM ${Tables.paymentMethods}',
        (DbRow r) => Rows.label('', r['name_i18n'], key: Rows.methodKey(Rows.s(r['code']))),
      ),
      items: await read(
        'SELECT id, name, name_i18n FROM ${Tables.catalogItems}',
        (DbRow r) => Rows.label(r['name'], r['name_i18n'], key: ReportStrings.noService),
      ),
      categories: await read(
        'SELECT id, name, name_i18n FROM ${Tables.departments}',
        (DbRow r) => Rows.label(r['name'], r['name_i18n'], key: ReportStrings.noCategory),
      ),
      members: await read(
        'SELECT id, display_name, is_system FROM ${Tables.members}',
        // The hidden member reads "Synapse team" (specs/016 US7).
        (DbRow r) => r['is_system'] == 1
            ? const ReportLabel.key(AuthStrings.teamName)
            : ReportLabel.text(Rows.s(r['display_name'])),
      ),
    );
  }

  /// The day after [day]: a timestamp is on or before [day] when it is before this.
  static String _next(String day) => ReportPeriod.shift(day, 1);

  @override
  Future<IncomeData> income(String fromDay, String toDay, {String? branchId}) async {
    final String sql = ReportsSql.payments(branch: branchId != null);
    final List<Object?> args = <Object?>[
      fromDay,
      toDay,
      ?branchId,
      fromDay,
      _next(toDay),
      ?branchId,
    ];
    final List<PaymentFact> payments = <PaymentFact>[
      for (final DbRow r in await db.getAll(sql, args))
        PaymentFact(
          id: r['id']! as String,
          day: Rows.s(r['day']),
          branchId: Rows.s(r['branch_id']),
          amountMinor: Rows.int_(r['amount_minor']),
          methodId: Rows.orNull(r['method_id']),
          methodKind: Rows.orNull(r['method_kind']),
          invoiceId: Rows.orNull(r['invoice_id']),
        ),
    ];
    final Map<String, List<LineFact>> lines = <String, List<LineFact>>{};
    final List<String> invoices = <String>{
      for (final PaymentFact p in payments)
        if (p.invoiceId != null) p.invoiceId!,
    }.toList();
    for (final DbRow r in await db.getAll(ReportsSql.linesOf, <Object?>[jsonEncode(invoices)])) {
      final LineFact l = LineFact(
        id: r['id']! as String,
        invoiceId: Rows.s(r['invoice_id']),
        totalMinor: Rows.int_(r['total_minor']),
        qty: Rows.int_(r['qty']),
        doctorId: Rows.orNull(r['doctor_id']),
        itemId: Rows.orNull(r['item_id']),
        categoryId: Rows.orNull(r['category_id']),
      );
      (lines[l.invoiceId] ??= <LineFact>[]).add(l);
    }
    for (final List<LineFact> ls in lines.values) {
      ls.sort((LineFact a, LineFact b) => a.id.compareTo(b.id));
    }
    return IncomeData(payments: payments, lines: lines, names: await names());
  }

  @override
  Future<List<ExpenseFact>> expenses(String fromDay, String toDay, {String? branchId}) async {
    final (String sql, List<Object?> args) = Rows.where(
      ReportsSql.expenses,
      <Object?>[fromDay, toDay],
      <String, String?>{'e.branch_id': branchId},
    );
    return <ExpenseFact>[
      for (final DbRow r in await db.getAll(sql, args))
        ExpenseFact(
          day: Rows.s(r['day']),
          branchId: Rows.s(r['branch_id']),
          amountMinor: Rows.int_(r['amount_minor']),
          categoryId: Rows.orNull(r['category_id']),
          category: Rows.label('', r['name_i18n'], key: ReportStrings.noCategory),
        ),
    ];
  }

  @override
  Future<PayLedger> payLedger(String toDay, {String? fromDay}) async {
    final Either<Failure, PayLedger> r = await pay
        .watchLedger(PayRange(toDay: toDay, fromDay: fromDay))
        .first;
    return r.fold((Failure f) => throw f, (PayLedger l) => l);
  }

  @override
  Future<List<CashDayFact>> cashDays(String fromDay, String toDay, {String? branchId}) async {
    final (String sql, List<Object?> args) = Rows.where(
      ReportsSql.cashDays,
      <Object?>[fromDay, toDay],
      <String, String?>{'d.branch_id': branchId},
    );
    return <CashDayFact>[
      for (final DbRow r in await db.getAll(sql, args))
        CashDayFact(
          id: r['id']! as String,
          day: Rows.s(r['day']),
          branchId: Rows.s(r['branch_id']),
          drawer: Rows.orNull(r['device_name']) != null
              ? ReportLabel.text(Rows.s(r['device_name']))
              : (Rows.orNull(r['device_code']) != null
                    ? ReportLabel.text(Rows.s(r['device_code']))
                    : const ReportLabel.key(ReportStrings.drawerUnknown)),
          openingMinor: Rows.int_(r['opening_minor']),
          expectedMinor: r['closed_at'] == null
              ? Rows.int_(r['live_expected'])
              : Rows.int_(r['closing_expected']),
          countedMinor: Rows.intOrNull(r['counted_minor']),
          differenceMinor: Rows.intOrNull(r['difference_minor']),
          closedAt: Rows.orNull(r['closed_at']),
          lateCount: Rows.int_(r['late_count']),
        ),
    ];
  }

  @override
  Future<List<DebtFact>> debts(String asOfDay, {String? branchId, String? doctorId}) async {
    String sql = ReportsSql.debts;
    final List<Object?> args = <Object?>[_next(asOfDay)];
    if (branchId != null) {
      sql += ' AND i.branch_id = ?';
      args.add(branchId);
    }
    if (doctorId != null) {
      sql +=
          ' AND (i.doctor_id = ? OR EXISTS (SELECT 1 FROM ${Tables.invoiceLines} l '
          'WHERE l.invoice_id = i.id AND l.doctor_id = ?))';
      args.addAll(<Object?>[doctorId, doctorId]);
    }
    return <DebtFact>[
      for (final DbRow r in await db.getAll(sql, args))
        if (Rows.int_(r['total_minor']) - Rows.int_(r['paid']) > 0)
          DebtFact(
            contactId: Rows.s(r['contact_id']),
            patient: ReportLabel.text(Rows.s(r['full_name'])),
            phone: Rows.orNull(r['phone_e164']),
            invoiceId: r['id']! as String,
            issuedDay: Rows.s(r['day']),
            owedMinor: Rows.int_(r['total_minor']) - Rows.int_(r['paid']),
          ),
    ];
  }

  @override
  Future<List<VisitFact>> visits(
    String fromDay,
    String toDay, {
    String? branchId,
    String? doctorId,
  }) async {
    final (String sql, List<Object?> args) = Rows.where(
      ReportsSql.visits,
      <Object?>[fromDay, _next(toDay)],
      <String, String?>{'v.branch_id': branchId, 'v.doctor_id': doctorId},
    );
    return <VisitFact>[
      for (final DbRow r in await db.getAll(sql, args))
        VisitFact(
          contactId: Rows.s(r['contact_id']),
          day: Rows.s(r['day']),
          firstDay: Rows.orNull(r['first_day']) ?? Rows.s(r['day']),
          branchId: Rows.orNull(r['branch_id']),
          doctorId: Rows.orNull(r['doctor_id']),
          source: Rows.orNull(r['source']),
        ),
    ];
  }

  @override
  Future<List<ApptFact>> appointments(
    String fromDay,
    String toDay, {
    String? branchId,
    String? doctorId,
  }) async {
    final (String sql, List<Object?> args) = Rows.where(
      ReportsSql.appointments,
      <Object?>[fromDay, toDay],
      <String, String?>{'a.branch_id': branchId, 'a.doctor_id': doctorId},
    );
    return <ApptFact>[
      for (final DbRow r in await db.getAll(sql, args))
        ApptFact(
          day: Rows.s(r['date']),
          status: Rows.s(r['status']),
          starts: Rows.orNull(r['starts']),
          doctorId: Rows.orNull(r['doctor_id']),
          branchId: Rows.orNull(r['branch_id']),
        ),
    ];
  }

  @override
  Future<List<ServiceLineFact>> serviceLines(
    String fromDay,
    String toDay, {
    String? branchId,
    String? doctorId,
  }) async {
    final (String sql, List<Object?> args) = Rows.where(
      ReportsSql.serviceLines,
      <Object?>[fromDay, _next(toDay)],
      <String, String?>{'i.branch_id': branchId, 'l.doctor_id': doctorId},
    );
    return <ServiceLineFact>[
      for (final DbRow r in await db.getAll(sql, args))
        ServiceLineFact(
          qty: Rows.int_(r['qty']),
          totalMinor: Rows.int_(r['total_minor']),
          itemId: Rows.orNull(r['item_id']),
          categoryId: Rows.orNull(r['category_id']),
          doctorId: Rows.orNull(r['doctor_id']),
        ),
    ];
  }

  @override
  Future<AuditPage> audit(
    String fromDay,
    String toDay, {
    String? memberId,
    String? action,
    int limit = 2000,
  }) async {
    final (String sql, List<Object?> args) = Rows.where(
      ReportsSql.audit,
      <Object?>[fromDay, _next(toDay)],
      <String, String?>{'a.actor_member_id': memberId, 'a.action': action},
    );
    final List<DbRow> rows = await db.getAll('$sql ORDER BY a.at DESC LIMIT ?', <Object?>[
      ...args,
      limit + 1,
    ]);
    return AuditPage(
      rows: <AuditFact>[
        for (final DbRow r in rows.take(limit))
          AuditFact(
            at: Rows.s(r['at']),
            entity: Rows.s(r['entity']),
            action: Rows.s(r['action']),
            memberId: Rows.orNull(r['actor_member_id']),
            reason: Rows.orNull(r['reason']),
          ),
      ],
      more: rows.length > limit,
      names: await names(),
    );
  }

  Future<ReportOptions> options() async {
    final ReportNames n = await names();
    Future<List<ReportChoice>> of(String sql, Map<String, ReportLabel> labels) async =>
        <ReportChoice>[
          for (final DbRow r in await db.getAll(sql))
            if (labels[r['id']] != null) ReportChoice(r['id']! as String, labels[r['id']]!),
        ];
    final DbRow? org = await db.getOptional('SELECT name FROM ${Tables.organizations} LIMIT 1');
    return ReportOptions(
      clinicName: Rows.s(org?['name']),
      branches: await of(
        'SELECT id FROM ${Tables.branches} WHERE is_active IS NOT 0 ORDER BY name',
        n.branches,
      ),
      doctors: await of(
        'SELECT id FROM ${Tables.doctors} WHERE deleted_at IS NULL AND is_active IS NOT 0 ORDER BY name',
        n.doctors,
      ),
      members: await of(
        'SELECT id FROM ${Tables.members} WHERE COALESCE(is_system, 0) = 0 ORDER BY display_name',
        n.members,
      ),
      actions: <String>[
        for (final DbRow r in await db.getAll(
          'SELECT DISTINCT action FROM ${Tables.auditLog} ORDER BY action',
        ))
          if (Rows.orNull(r['action']) != null) Rows.s(r['action']),
      ],
    );
  }

  /// Branch days from [sinceDay] on whose drawers are all closed, live.
  Stream<List<DayClosed>> watchDaysClosed(String sinceDay) => db
      .watch(ReportsSql.daysClosed, parameters: <Object?>[sinceDay])
      .asyncMap((List<DbRow> rows) async {
        final ReportNames n = await names();
        return <DayClosed>[
          for (final DbRow r in rows)
            if (Rows.int_(r['n']) > 0 && Rows.int_(r['n']) == Rows.int_(r['closed']))
              DayClosed(
                branchId: Rows.s(r['branch_id']),
                day: Rows.s(r['day']),
                branch:
                    n.branches[Rows.s(r['branch_id'])] ??
                    const ReportLabel.key(ReportStrings.noBranch),
              ),
        ];
      });

  Future<Set<String>> seenNotices() async {
    final String? raw = await settings.readValue(noticesKey);
    if (raw == null || raw.isEmpty) {
      return <String>{};
    }
    try {
      final Object? j = jsonDecode(raw);
      return j is List ? <String>{for (final Object? e in j) '$e'} : <String>{};
    } on FormatException {
      return <String>{};
    }
  }

  /// Keeps the newest 200 keys.
  Future<void> markNoticesSeen(Set<String> keys) async {
    String dayOf(String k) => k.contains('@') ? k.substring(k.indexOf('@') + 1) : k;
    final List<String> all = <String>{...await seenNotices(), ...keys}.toList()
      ..sort((String a, String b) => '${dayOf(a)}$a'.compareTo('${dayOf(b)}$b'));
    final List<String> keep = all.length > 200 ? all.sublist(all.length - 200) : all;
    await settings.writeValue(noticesKey, jsonEncode(keep));
  }
}
