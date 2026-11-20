import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:synapse/app.dart';
import 'package:synapse/app_providers.dart';
import 'package:synapse/core/auth/data/session_identity.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/domain/usecases/session_usecases.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/router/app_router.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/dev_tools.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/dev_gallery/domain/usecases/sample_data_usecases.dart';
import 'package:synapse/features/doctor_pay/domain/doctor_pay_usecases.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/pay_links.dart';
import 'package:synapse/features/doctor_pay/domain/rules/plan_presets.dart';
import 'package:synapse/features/queue/data/datasources/local_queue_datasource.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';

import '../helpers/fake_session_repo.dart';
import '../helpers/in_memory_secure_store.dart';
import '../helpers/pump_app.dart';
import '../helpers/test_database.dart';

/// Microsoft Store screenshots: the real app over a busy test clinic, one set per listing
/// language. Skipped unless STORE_SHOTS=1 (see docs/windows-release.md).
///   STORE_SHOTS=1 STORE_SHOTS_OUT=build/store_shots flutter test test/store_shots
void main() {
  final bool run = Platform.environment['STORE_SHOTS'] == '1';
  final String out = Platform.environment['STORE_SHOTS_OUT'] ?? 'build/store_shots';
  final String only = Platform.environment['STORE_SHOTS_ONLY'] ?? '';

  for (final Variant v in variants) {
    if (only.isNotEmpty && !only.split(',').contains(v.id)) {
      continue;
    }
    testWidgets(
      'store shots ${v.id}',
      (WidgetTester tester) async {
        await _shoot(tester, v, '$out/raw/${v.id}');
      },
      skip: !run,
      timeout: const Timeout(Duration(minutes: 10)),
    );
  }
}

const String _today = '2026-11-22';

Future<void> _shoot(WidgetTester tester, Variant v, String dir) async {
  late TestDatabase t;
  await tester.runAsync(() async {
    t = await TestDatabase.open();
    t.clock.current = DateTime.utc(2026, 11, 22, 7, 45);
    DevTools.debugOverride = true;
    registerDependencies(
      database: t.db,
      clock: t.clock,
      identity: SessionIdentity(practiceFallback: const TemporaryIdentity()),
      secureStore: InMemorySecureStore(),
    );
    await _seed(t, v);
  });
  DevTools.debugOverride = false;
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    (MethodCall call) async => t.dir.path,
  );
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await tester.runAsync(EasyLocalization.ensureInitialized);
  await setSurface(tester, const Size(1440, 810));
  final GlobalKey key = GlobalKey();
  final GoRouter router = AppRouter.create();
  final CurrentMember owner = CurrentMember(
    memberId: const TemporaryIdentity().memberId,
    displayName: v.ownerName,
    roleKey: RoleKey.owner,
    permissions: Permission.values.toSet(),
  );
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: EasyLocalization(
        supportedLocales: const <Locale>[
          Locale('ar', 'EG'),
          Locale('ar', 'SA'),
          Locale('ar'),
          Locale('en'),
        ],
        path: 'assets/translations',
        startLocale: v.locale,
        fallbackLocale: const Locale('en'),
        saveLocale: false,
        assetLoader: const FileAssetLoader(),
        child: AppProviders(
          child: BlocProvider<SessionBloc>(
            create: (_) => SessionBloc(
              watchSignedInMembersUsecase: WatchSignedInMembersUsecase(repo: FakeSessionRepo()),
            )..add(Unlocked(owner)),
            child: SynapseApp(router: router),
          ),
        ),
      ),
    ),
  );

  Future<void> settle([int rounds = 30]) async {
    for (int i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> snap(String name) async {
    await tester.runAsync(() async {
      final RenderRepaintBoundary b =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final ui.Image img = await b.toImage(pixelRatio: 2);
      final ByteData? data = await img.toByteData(format: ui.ImageByteFormat.png);
      Directory(dir).createSync(recursive: true);
      File('$dir/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
  }

  await settle();
  for (final ({String name, String route}) s in <({String name, String route})>[
    (name: 'desk', route: '/desk'),
    (name: 'queue', route: '/queue'),
    (name: 'calendar', route: '/calendar'),
    (name: 'money', route: '/money'),
    (name: 'reports', route: '/reports'),
    (name: 'summary', route: '/reports/daily_summary?day=$_today'),
    (name: 'income', route: '/reports/income'),
    (name: 'doctors', route: '/reports/doctors'),
    (name: 'patients', route: '/patients'),
  ]) {
    router.go(s.route);
    await settle(s.route.startsWith('/reports') ? 120 : 40);
    await snap(s.name);
  }
  // The voice call: press "Call next" on the queue and catch the call bar.
  router.go('/desk');
  await settle();
  final Finder next = find.byWidgetPredicate(
    (Widget w) =>
        w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('next_in_'),
  );
  if (next.evaluate().isNotEmpty) {
    await tester.tap(next.first, warnIfMissed: false);
    await settle(10);
  }
  await snap('desk_calling');
  await tester.runAsync(() async {
    final DbRow? call = await t.db.getOptional(
      'SELECT t.ticket_no, c.full_name, d.name FROM queue_tickets t '
      'JOIN contacts c ON c.id = t.contact_id JOIN doctors d ON d.id = t.doctor_id '
      "WHERE t.status = 'called' ORDER BY t.called_at DESC LIMIT 1",
    );
    File('$dir/call.json').writeAsStringSync(
      jsonEncode(<String, Object?>{
        'ticket': call?['ticket_no'],
        'patient': call?['full_name'],
        'doctor': call?['name'],
      }),
    );
  });
  router.go('/queue');
  await settle(10);
  await snap('queue_calling');

  // The sync engine keeps the database busy after the last picture; the pictures are written.
  exit(0);
  // ignore: dead_code
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 5));
  await tester.runAsync(() async {
    await getIt.reset();
    await t.dispose();
  });
}

/// Fills the clinic: the dev tools' test clinic, renamed for the market, then a busy morning.
Future<void> _seed(TestDatabase t, Variant v) async {
  final AppDatabase db = t.db;
  const TemporaryIdentity id = TemporaryIdentity();
  await _exec(
    db,
    'INSERT INTO organizations (id, name, settings, currency, timezone) VALUES (?, ?, ?, ?, ?)',
    <Object?>[
      id.orgId,
      v.clinic,
      jsonEncode(<String, Object>{'country': v.country}),
      v.currency,
      v.timezone,
    ],
  );
  await _exec(
    db,
    'INSERT INTO branches (id, org_id, name, code, is_active) VALUES (?, ?, ?, ?, 1)',
    <Object?>[id.branchId, id.orgId, v.branch, 'MAIN'],
  );
  // A week of past work (for the reports), then today.
  for (int d = 15; d <= 22; d++) {
    if (DateTime(2026, 11, d).weekday == DateTime.friday) {
      continue;
    }
    t.clock.current = DateTime.utc(2026, 11, d, 7, 45);
    (await getIt<FillTestClinicUsecase>()(
      params: const NoParams(),
    )).fold((Object f) => throw StateError('fill $d: $f'), (_) {});
  }

  // Names and phones of the market.
  final List<DbRow> doctors = await db.getAll('SELECT id FROM doctors ORDER BY created_at, id');
  for (int i = 0; i < doctors.length; i++) {
    await _exec(db, 'UPDATE doctors SET name = ?, search_text = ? WHERE id = ?', <Object?>[
      v.doctors[i % v.doctors.length],
      v.doctors[i % v.doctors.length],
      doctors[i]['id'],
    ]);
  }
  final List<DbRow> people = await db.getAll('SELECT id FROM contacts ORDER BY created_at, id');
  for (int i = 0; i < people.length; i++) {
    final String name = v.patients[i % v.patients.length];
    await _exec(
      db,
      'UPDATE contacts SET full_name = ?, search_text = ?, phone_e164 = ? WHERE id = ?',
      <Object?>[name, name, v.phone(i), people[i]['id']],
    );
  }

  // Pay plans for every doctor, then their earnings since the first of the month.
  final List<PayPreset> presets = <PayPreset>[
    PayPreset.percent,
    PayPreset.salaryPercent,
    PayPreset.perVisit,
    PayPreset.percentAfterLab,
  ];
  for (int i = 0; i < doctors.length; i++) {
    final String doctorId = doctors[i]['id']! as String;
    final PlanPreset p = PlanPresets.all.firstWhere(
      (PlanPreset x) => x.preset == presets[i % presets.length],
    );
    final PayPlan plan = p.apply(
      PayPlan(id: 'plan-$i-$doctorId', doctorId: doctorId, validFrom: '2026-11-01'),
    );
    (await getIt<SavePayPlanUsecase>()(
      params: plan,
    )).fold((Object f) => throw StateError('plan: $f'), (_) {});
    await getIt<ApplyBackfillUsecase>()(
      params: BackfillParams(doctorId: doctorId, fromDay: '2026-11-01'),
    );
  }

  // A busy morning: everyone booked has arrived, each doctor has someone in the room, and two
  // finished visits wait to pay.
  final LocalQueueDatasource queue = getIt<LocalQueueDatasource>();
  final List<AppointmentEntity> arrivals = await queue
      .watchArrivals(id.branchId, DateTime(2026, 11, 22))
      .first;
  for (final AppointmentEntity a in arrivals.take(
    arrivals.length < 12 ? arrivals.length - 2 : 10,
  )) {
    try {
      await queue.arrive(
        ArriveParams(member: null, appointment: a, settings: const BookingSettings()),
      );
    } on Object {
      // already arrived
    }
  }
  t.clock.current = t.clock.current.add(const Duration(minutes: 35));
  for (int i = 0; i < doctors.length; i++) {
    final String doctorId = doctors[i]['id']! as String;
    Future<TicketEntity?> callOne() async {
      final List<TicketEntity> waiting =
          (await queue.watchQueue(id.branchId, DateTime(2026, 11, 22)).first)
              .where((TicketEntity x) => x.doctorId == doctorId && x.status == TicketStatus.waiting)
              .toList()
            ..sort((TicketEntity a, TicketEntity b) => a.ticketNo.compareTo(b.ticketNo));
      if (waiting.length < 2) {
        return null;
      }
      return queue.callNext(CallNextParams(member: null, ordered: waiting));
    }

    try {
      if (i < 2) {
        final TicketEntity? done = await callOne();
        if (done != null) {
          await queue.setStage(StageParams(member: null, ticket: done, stage: TicketStage.done));
        }
      }
      final TicketEntity? room = await callOne();
      if (room != null) {
        await queue.setStage(StageParams(member: null, ticket: room, stage: TicketStage.inRoom));
      }
    } on Object {
      // a refused step keeps the rest
    }
  }
  t.clock.current = t.clock.current.add(const Duration(minutes: 20));
}

Future<void> _exec(AppDatabase db, String sql, List<Object?> args) =>
    db.writeTransaction((DbTransaction tx) => tx.executeLocal(sql, args));

class Variant {
  const Variant({
    required this.id,
    required this.locale,
    required this.country,
    required this.currency,
    required this.timezone,
    required this.clinic,
    required this.branch,
    required this.ownerName,
    required this.doctors,
    required this.patients,
    required this.phonePrefix,
    required this.phoneDigits,
  });

  final String id;
  final Locale locale;
  final String country;
  final String currency;
  final String timezone;
  final String clinic;
  final String branch;
  final String ownerName;
  final List<String> doctors;
  final List<String> patients;
  final String phonePrefix;
  final int phoneDigits;

  String phone(int i) {
    final String n = '${(i * 7919 + 1234567) % 10000000}'.padLeft(phoneDigits, '3');
    return '$phonePrefix${n.substring(n.length - phoneDigits)}';
  }
}

const List<Variant> variants = <Variant>[
  Variant(
    id: 'ar-EG',
    locale: Locale('ar', 'EG'),
    country: 'EG',
    currency: 'EGP',
    timezone: 'Africa/Cairo',
    clinic: 'مجمع الشفاء الطبي',
    branch: 'فرع مدينة نصر',
    ownerName: 'د. كريم',
    doctors: <String>['هالة سمير', 'أحمد فؤاد', 'منى عادل', 'كريم نصار'],
    patients: <String>[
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
      'مصطفى كامل',
      'رنا جمال',
      'خالد عبد الرحمن',
      'دينا شوقي',
      'محمود رضا',
      'آية محمد',
      'شريف لطفي',
      'نادين وجدي',
    ],
    phonePrefix: '+2010',
    phoneDigits: 8,
  ),
  Variant(
    id: 'ar-SA',
    locale: Locale('ar', 'SA'),
    country: 'SA',
    currency: 'SAR',
    timezone: 'Asia/Riyadh',
    clinic: 'مجمع النخبة الطبي',
    branch: 'فرع العليا',
    ownerName: 'د. فيصل',
    doctors: <String>['نورة القحطاني', 'فهد العتيبي', 'ريم الشهري', 'عبدالله الدوسري'],
    patients: <String>[
      'محمد العتيبي',
      'سارة القحطاني',
      'عبدالرحمن الشمري',
      'نوف الحربي',
      'فيصل الدوسري',
      'ريم الغامدي',
      'تركي المطيري',
      'هيا الزهراني',
      'سلطان العنزي',
      'لمى السبيعي',
      'خالد الشهري',
      'جود العمري',
      'ناصر القرني',
      'شهد المالكي',
      'بندر الرشيدي',
      'أمل الجهني',
      'سعود البقمي',
      'رهف الحارثي',
      'ماجد السهلي',
      'العنود الخالدي',
      'يزيد الشهراني',
      'دانة العسيري',
      'راكان البلوي',
      'غادة التميمي',
    ],
    phonePrefix: '+9665',
    phoneDigits: 8,
  ),
  Variant(
    id: 'en',
    locale: Locale('en'),
    country: 'AE',
    currency: 'AED',
    timezone: 'Asia/Dubai',
    clinic: 'Nile Care Polyclinic',
    branch: 'Downtown',
    ownerName: 'Dr Karim',
    doctors: <String>['Hala Samir', 'Ahmed Fouad', 'Mona Adel', 'Karim Nassar'],
    patients: <String>[
      'Ahmed Mostafa',
      'Sarah Ibrahim',
      'Omar Sherif',
      'Layla Hassan',
      'Youssef Said',
      'Nour Fouad',
      'Mariam Abdullah',
      'Khaled Rahman',
      'Hana Othman',
      'Tarek Ibrahim',
      'Salma Fouad',
      'Ali Hassan',
      'Dina Shawky',
      'Karim Zaki',
      'Rania Gamal',
      'Faisal Ahmed',
      'Emily Carter',
      'Daniel Brooks',
      'Aisha Khan',
      'Ravi Menon',
      'Sofia Rossi',
      'James Wilson',
      'Fatima Noor',
      'Adam Lewis',
    ],
    phonePrefix: '+97150',
    phoneDigits: 7,
  ),
];
