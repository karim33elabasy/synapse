import 'dart:math';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/features/billing/data/datasources/local_billing_datasource.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/booking/data/datasources/local_booking_datasource.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/entities/doctor_hours.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/booking/domain/rules/free_times.dart';
import 'package:synapse/features/cash/data/datasources/local_cash_datasource.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/domain/params/cash_params.dart';
import 'package:synapse/features/cash/domain/rules/cash_rules.dart';
import 'package:synapse/features/catalog/data/datasources/local_catalog_datasource.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';
import 'package:synapse/features/catalog/domain/repo/preset_repo.dart';
import 'package:synapse/features/dev_gallery/domain/test_clinic_result.dart';
import 'package:synapse/features/doctors/data/datasources/local_doctors_datasource.dart';
import 'package:synapse/features/doctors/domain/params/doctor_params.dart';
import 'package:synapse/features/queue/data/datasources/local_queue_datasource.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/domain/rules/queue_rules.dart';

/// Fills the clinic with everything the app can show so far (development tools only): specialties
/// and services from the ready list with prices, doctors with working hours, patients, a week of
/// bookings and today's queue. It writes through the same data sources the screens use, so the
/// rows are checked and synced like real ones. Running it again adds what is missing and books more.
class TestClinicDatasource {
  const TestClinicDatasource({
    required this.db,
    required this.identity,
    required this.clock,
    required this.presets,
    required this.catalog,
    required this.doctors,
    required this.booking,
    required this.queue,
    this.billing,
    this.cash,
  });

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;
  final PresetRepo presets;
  final LocalCatalogDatasource catalog;
  final LocalDoctorsDatasource doctors;
  final LocalBookingDatasource booking;
  final LocalQueueDatasource queue;

  /// When given, the test clinic also gets visits, invoices and payments.
  final LocalBillingDatasource? billing;

  /// When given, a cash day is opened before the money rows, so the test payments land on it (slice 006).
  final LocalCashDatasource? cash;

  static const String patientPrefix = 'TST-';
  static const List<int> _prices = <int>[15000, 20000, 25000, 30000, 50000, 75000];
  static const List<String> _doctorNames = <String>[
    'هالة سمير',
    'أحمد فؤاد',
    'منى عادل',
    'كريم نصار',
  ];
  static const List<String> _patientNames = <String>[
    'أحمد مصطفى',
    'محمد حسن',
    'سارة إبراهيم',
    'منى السيد',
    'عمر الشريف',
    'نور فؤاد',
    'يوسف سعيد',
    'هدى منصور',
    'كريم زكي',
    'ياسمين عثمان',
    'علي حسن',
    'مريم عبد الله',
    'طارق إبراهيم',
    'سلمى فؤاد',
    'هاني سعيد',
    'إيمان منصور',
    'Ahmed Samir',
    'Mona Adel',
    'Omar Nasser',
    'Sara Fouad',
    'Youssef Zaki',
    'Nour Hassan',
    'Karim Said',
    'Hana Othman',
  ];

  Future<TestClinicResult> fill() async {
    final Random random = Random(7);
    final ClinicNow now = ClinicTime.at(clock.now(), ClinicTime.clinicZone);
    final String branch = identity.branchId;

    // 1. Specialties and services from the ready list, then a price for each one without.
    final Either<Failure, PresetCatalog> loaded = await presets.loadPreset();
    final PresetCatalog preset = loaded.fold((Failure f) => throw f, (PresetCatalog p) => p);
    final List<PresetSpecialty> chosen = preset.specialties.take(3).toList();
    await catalog.applyPreset(
      specialties: chosen,
      chosenServiceKeys: <String, Set<String>>{
        for (final PresetSpecialty s in chosen)
          s.key: <String>{for (final PresetService x in s.services) x.key},
      },
      languageCode: 'ar',
    );
    final List<DbRow> items = await db.getAll(
      "SELECT id, default_price_minor FROM ${Tables.catalogItems} WHERE kind = 'service' "
      'AND deleted_at IS NULL',
    );
    for (final DbRow r in items) {
      if (r['default_price_minor'] == null) {
        await catalog.setClinicPrice(
          itemId: r['id']! as String,
          newMinor: _prices[random.nextInt(_prices.length)],
          note: 'test clinic',
        );
      }
    }

    // 2. Doctors, one per specialty in turn, with Saturday to Thursday hours.
    final List<DbRow> departments = await db.getAll(
      'SELECT id FROM ${Tables.departments} WHERE is_active = 1 AND deleted_at IS NULL ORDER BY name',
    );
    final List<String> doctorIds = <String>[];
    for (int i = 0; i < _doctorNames.length && departments.isNotEmpty; i++) {
      final DbRow? existing = await db.getOptional(
        'SELECT id FROM ${Tables.doctors} WHERE name = ? AND deleted_at IS NULL',
        <Object?>[_doctorNames[i]],
      );
      if (existing != null) {
        doctorIds.add(existing['id']! as String);
        continue;
      }
      final Object id = await doctors.saveDoctor(
        SaveDoctorParams(
          name: _doctorNames[i],
          title: 'د.',
          departmentId: departments[i % departments.length]['id']! as String,
          offersAllOfSpecialty: true,
          phoneInput: '0100000000${i + 1}',
          confirmedDuplicate: true,
        ),
      );
      if (id is! String) {
        continue;
      }
      doctorIds.add(id);
      final DbRow schedule = (await db.getOptional(
        "SELECT id FROM ${Tables.doctorSchedules} WHERE doctor_id = ? AND kind = 'regular'",
        <Object?>[id],
      ))!;
      await db.writeTransaction((DbTransaction tx) async {
        for (final int weekday in <int>[6, 7, 1, 2, 3, 4]) {
          for (final (String, String) p in <(String, String)>[
            ('10:00', '14:00'),
            ('17:00', '22:00'),
          ]) {
            await tx.insert(Tables.doctorPeriods, <String, Object?>{
              'schedule_id': schedule['id'],
              'doctor_id': id,
              'branch_id': branch,
              'weekday': weekday,
              'starts': p.$1,
              'ends': p.$2,
            });
          }
        }
      });
    }

    // 3. Patients (their numbers start with TST-).
    final List<String> patientIds = <String>[];
    final List<DbRow> had = await db.getAll(
      'SELECT id FROM ${Tables.contacts} WHERE ${ContactsCols.code} LIKE ?',
      <Object?>['$patientPrefix%'],
    );
    patientIds.addAll(had.map((DbRow r) => r['id']! as String));
    if (patientIds.isEmpty) {
      await db.writeTransaction((DbTransaction tx) async {
        for (int i = 0; i < _patientNames.length; i++) {
          final String name = _patientNames[i];
          final String code = '$patientPrefix${(i + 1).toString().padLeft(4, '0')}';
          final String phone = '+2011${(10000000 + random.nextInt(89999999))}';
          patientIds.add(
            await tx.insert(Tables.contacts, <String, Object?>{
              ContactsCols.code: code,
              ContactsCols.fullName: name,
              ContactsCols.phoneE164: phone,
              ContactsCols.birthDateIsEstimate: 0,
              ContactsCols.source: 'import',
              ContactsCols.lifecycle: 'active',
              ContactsCols.searchText: SearchNormalizer.buildSearchText(
                fullName: name,
                code: code,
                phones: <String?>[phone],
              ),
            }),
          );
        }
      });
    }

    // 4. A week of bookings: up to four per doctor per working day, at real free times.
    int bookings = 0;
    for (int d = 0; d < 7; d++) {
      final DateTime day = DateTime(now.date.year, now.date.month, now.date.day + d);
      for (final String doctorId in doctorIds) {
        final DoctorHours hours = await booking.watchDoctorHours(doctorId).first;
        final List<AppointmentEntity> taken = await booking.watchDoctorDay(doctorId, day).first;
        final List<FreeTime> free = FreeTimes.of(
          periods: hours.on(day, branchId: branch),
          booked: taken,
          minutes: 30,
          settings: const BookingSettings(),
        );
        for (int k = 0; k < min(4, free.length); k++) {
          final FreeTime t = free[(k * 3) % free.length];
          try {
            // As in the app: no service is chosen and the visit type follows the clinic's rule.
            final String contactId = patientIds[random.nextInt(patientIds.length)];
            final VisitAdvice advice = await booking.advise(contactId, doctorId, day);
            await booking.book(
              BookParams(
                member: null,
                contactId: contactId,
                doctorId: doctorId,
                branchId: branch,
                date: day,
                startsMin: t.startsMin,
                minutes: 30,
                settings: const BookingSettings(),
                kind: advice.kind,
                kindSuggested: advice.kind,
                followUpOf: advice.kind == AppointmentKind.followUp ? advice.last?.visitId : null,
                source: random.nextBool() ? AppointmentSource.phone : AppointmentSource.desk,
                sameDayConfirmed: true,
              ),
            );
            bookings++;
          } on Failure {
            // The time was taken in the meantime: skip it.
          }
        }
      }
    }

    // 5. Today's queue: some arrive; with the first doctor one is called, one in the room, one done.
    int tickets = 0;
    final List<AppointmentEntity> arrivals = await queue.watchArrivals(branch, now.date).first;
    final List<AppointmentEntity> toArrive = arrivals.take(6).toList();
    for (final AppointmentEntity a in toArrive) {
      await queue.arrive(
        ArriveParams(member: null, appointment: a, settings: const BookingSettings()),
      );
      tickets++;
    }
    if (doctorIds.isNotEmpty) {
      final List<TicketEntity> all = await queue.watchQueue(branch, now.date).first;
      final List<TicketEntity> waiting = QueueOrder.of(
        all
            .where(
              (TicketEntity t) => t.doctorId == doctorIds.first && t.status == TicketStatus.waiting,
            )
            .toList(),
        QueueRule.firstDue,
        now.minutes,
      );
      if (waiting.length >= 3) {
        final TicketEntity done = await queue.callNext(
          CallNextParams(member: null, ordered: waiting),
        );
        await queue.setStage(StageParams(member: null, ticket: done, stage: TicketStage.done));
        final TicketEntity room = await queue.callNext(
          CallNextParams(member: null, ordered: waiting.sublist(1)),
        );
        await queue.setStage(StageParams(member: null, ticket: room, stage: TicketStage.inRoom));
        await queue.callNext(CallNextParams(member: null, ordered: waiting.sublist(2)));
      }
    }
    // A walk-in for the second doctor.
    if (doctorIds.length > 1 && patientIds.isNotEmpty) {
      try {
        await queue.addWalkIn(
          WalkInParams(
            member: null,
            contactId: patientIds.last,
            doctorId: doctorIds[1],
            branchId: branch,
            settings: const BookingSettings(),
            overConfirmed: true,
          ),
        );
        tickets++;
      } on Failure {
        // not working today
      }
    }

    // 6a. A cash day for this PC (opening 500.00) on the clinic's working date, so the payments below carry it.
    // A day already open (today's or an older one) is left as it is, and nothing is moved on it.
    final LocalCashDatasource? drawer = cash;
    String? testDayId;
    if (drawer != null) {
      try {
        final CashSettings rules = await drawer.settings();
        final String date = WorkingDate.of(clock.now().toLocal(), rules.dayChangeHour);
        if (await drawer.watchOpenDay().first == null) {
          testDayId = await drawer.openDay(
            OpenDayParams(businessDate: date, countedMinor: 50000, differenceReason: 'test clinic'),
          );
        }
      } on Object {
        // the clock guard refused, or the date was closed already: the money rows are written anyway
      }
    }

    // 6. Money: visits paid in full, in part and not at all, a deposit, a void and a refund.
    int invoices = 0;
    final LocalBillingDatasource? money = billing;
    if (money != null && patientIds.length >= 5 && doctorIds.isNotEmpty) {
      DbRow? cash = await db.getOptional(
        "SELECT id FROM ${Tables.paymentMethods} WHERE code = 'cash' AND deleted_at IS NULL",
      );
      if (cash == null) {
        final String id = await db.writeTransaction(
          (DbTransaction tx) => tx.insert(Tables.paymentMethods, <String, Object?>{
            'code': 'cash',
            'kind': 'cash',
            'name_i18n': '{}',
            'needs_reference': 0,
            'sort': 0,
            'is_active': 1,
          }),
        );
        cash = <String, Object?>{'id': id};
      }
      final String methodId = cash['id']! as String;
      final List<DbRow> priced = await db.getAll(
        'SELECT id, name, default_price_minor FROM ${Tables.catalogItems} '
        "WHERE kind = 'service' AND default_price_minor IS NOT NULL AND deleted_at IS NULL "
        'ORDER BY name LIMIT 6',
      );
      if (priced.length >= 2) {
        VisitLineParams line(DbRow r) => VisitLineParams(
          itemId: r['id']! as String,
          description: r['name']! as String,
          qty: 1,
          unitPriceMinor: r['default_price_minor']! as int,
          listPriceMinor: r['default_price_minor']! as int,
        );
        // [grant]: the doctor gave a free follow-up within 14 days (specs/visit-flow).
        Future<RecordVisitResult> visit(int n, List<DbRow> rows, int? pay, {bool grant = false}) =>
            money.recordVisit(
              RecordVisitParams(
                contactId: patientIds[n],
                doctorId: doctorIds.first,
                branchId: branch,
                roundMinor: 100,
                lines: <VisitLineParams>[for (final DbRow r in rows) line(r)],
                collect: pay == null ? null : CollectPart(amountMinor: pay, methodId: methodId),
                followUpDays: grant ? 14 : null,
                followUpFee: grant ? 'free' : null,
              ),
            );
        final int full =
            (priced[0]['default_price_minor']! as int) + (priced[1]['default_price_minor']! as int);
        final RecordVisitResult paid = await visit(0, priced.take(2).toList(), full, grant: true);
        final RecordVisitResult part = await visit(1, priced.take(2).toList(), full ~/ 2);
        await visit(2, <DbRow>[priced[0]], null);
        final RecordVisitResult toVoid = await visit(3, <DbRow>[priced[1]], null);
        await money.voidInvoice(
          VoidInvoiceParams(
            invoiceId: toVoid.invoiceIds.first,
            reasonCode: 'wrong_service',
            reasonText: 'wrong_service',
          ),
        );
        await money.deposit(
          DepositParams(contactId: patientIds[4], amountMinor: 100000, methodId: methodId),
        );
        final DbRow? payment = await db.getOptional(
          "SELECT id FROM ${Tables.payments} WHERE kind = 'payment' AND contact_id = ? LIMIT 1",
          <Object?>[patientIds[0]],
        );
        if (payment != null) {
          await money.refund(
            RefundParams(
              paymentId: payment['id']! as String,
              amountMinor: 5000,
              reasonCode: 'overcharged',
              reasonText: 'overcharged',
            ),
          );
        }
        invoices = <RecordVisitResult>[paid, part].length + 3;
      }
    }

    if (drawer != null && testDayId != null) {
      try {
        final DbRow? owner = await db.getOptional(
          "SELECT id FROM ${Tables.cashAccounts} WHERE kind = 'owner' AND deleted_at IS NULL LIMIT 1",
        );
        if (owner != null) {
          await drawer.transfer(
            TransferParams(toAccountId: owner['id']! as String, amountMinor: 10000),
          );
        }
      } on Object {
        // no open day: nothing to move
      }
    }

    return TestClinicResult(
      invoices: invoices,
      services: items.length,
      doctors: doctorIds.length,
      patients: patientIds.length,
      bookings: bookings,
      tickets: tickets,
    );
  }
}
