import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/approvals/presentation/ask_approval.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_repo.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/domain/repo/billing_repo.dart';
import 'package:synapse/features/billing/domain/rules/discount_math.dart';
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';
import 'package:synapse/features/billing/presentation/manager/record_visit_cubit.dart';
import 'package:synapse/features/billing/presentation/record_visit_sheet.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/repo/catalog_repo.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_service_rule_entity.dart';
import 'package:synapse/features/doctors/domain/repo/doctors_repo.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';

import '../../../helpers/parked_sync.dart';
import '../../../helpers/pump_app.dart';

Stream<Either<Failure, T>> _one<T>(T v) => Stream<Either<Failure, T>>.value(Right<Failure, T>(v));

class _Doctors implements DoctorsRepo {
  @override
  Stream<Either<Failure, DoctorEntity?>> watchDoctor(String id) => _one<DoctorEntity?>(
    const DoctorEntity(
      id: 'd1',
      name: 'Hala',
      departmentId: 'dep',
      offersAllOfSpecialty: true,
      isActive: true,
    ),
  );

  @override
  Stream<Either<Failure, List<DoctorServiceRuleEntity>>> watchServiceRules(String id) =>
      _one(const <DoctorServiceRuleEntity>[]);

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('not used');
}

class _Offered extends WatchOfferedServicesUsecase {
  _Offered() : super(doctorsRepo: _Doctors(), catalogRepo: _Catalog());

  @override
  Stream<Either<Failure, List<ServiceEntity>>> call({required String params}) =>
      _one(<ServiceEntity>[ServiceEntity.fake(id: 's1', name: 'Scaling', departmentId: 'dep')]);
}

class _Catalog implements CatalogRepo {
  @override
  Stream<Either<Failure, List<ServiceEntity>>> watchServices({
    String query = '',
    String? departmentId,
    bool onlyNeedingPrice = false,
    bool includeInactive = false,
  }) => _one(<ServiceEntity>[ServiceEntity.fake(id: 's1', name: 'Scaling', departmentId: 'dep')]);

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('not used');
}

class _Rules implements ClinicRulesRepo {
  @override
  Stream<Either<Failure, ClinicRules>> watchClinicRules() => _one(const ClinicRules());

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('not used');
}

class _Billing implements BillingRepo {
  _Billing({this.limit});

  final int? limit;
  RecordVisitParams? saved;

  @override
  Stream<Either<Failure, List<PaymentMethodEntity>>> watchMethods() =>
      _one(const <PaymentMethodEntity>[
        PaymentMethodEntity(
          id: 'm1',
          code: 'cash',
          kind: PaymentMethodKind.cash,
          nameAr: '',
          nameEn: '',
          needsReference: false,
          sort: 0,
          isActive: true,
        ),
      ]);

  @override
  Stream<Either<Failure, List<DiagnosisOption>>> watchDiagnoses() =>
      _one(const <DiagnosisOption>[]);

  @override
  Stream<Either<Failure, PatientBalance>> watchBalance(String contactId) =>
      _one(const PatientBalance(0));

  @override
  Future<Either<Failure, ListPrice>> listPrice(ListPriceParams params) async =>
      const Right<Failure, ListPrice>(ListPrice(50000));

  @override
  Future<Either<Failure, int?>> maxDiscountPct() async => Right<Failure, int?>(limit);

  @override
  Future<Either<Failure, RecordVisitResult>> recordVisit(RecordVisitParams params) async {
    saved = params;
    return const Right<Failure, RecordVisitResult>(
      RecordVisitResult(
        visitId: 'v1',
        invoiceIds: <String>['i1'],
        totalMinor: 45000,
        paidMinor: 20000,
        receiptNo: 'LOC-A-R000001',
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('not used');
}

class _Asker implements ApprovalAsker {
  final List<String> dropped = <String>[];

  @override
  Future<void> drop(String approvalId) async => dropped.add(approvalId);

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('not used');
}

RecordVisitCubit _cubit(
  _Billing repo, {
  ApprovalAsker? approvals,
  RecordVisitArgs args = const RecordVisitArgs(
    contactId: 'c1',
    patientName: 'Ahmed',
    doctorId: 'd1',
    branchId: 'b1',
    currency: 'EGP',
  ),
}) => RecordVisitCubit(
  args: args,
  member: const CurrentMember(
    memberId: 'm',
    displayName: 'Mona',
    roleKey: RoleKey.receptionist,
    permissions: <Permission>{
      Permission.visitsRecord,
      Permission.billingIssue,
      Permission.billingCollect,
    },
  ),
  roundMinor: 100,
  watchOffered: _Offered(),
  watchRules: WatchClinicRulesUsecase(repo: _Rules()),
  loadLimit: LoadDiscountLimitUsecase(repo: repo),
  watchDiagnoses: WatchDiagnosesUsecase(repo: repo),
  watchMethods: WatchPaymentMethodsUsecase(repo: repo),
  watchBalance: WatchPatientBalanceUsecase(repo: repo),
  resolvePrice: ResolveListPriceUsecase(repo: repo),
  record: RecordVisitAndBillUsecase(repo: repo),
  approvals: approvals,
);

Future<void> _settle() async {
  for (int i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  test(
    'T043: an over-limit discount saves once approved; a bill change drops the approval',
    () async {
      final _Billing repo = _Billing(limit: 10);
      final _Asker asker = _Asker();
      final RecordVisitCubit cubit = _cubit(repo, approvals: asker);
      await _settle();
      await cubit.toggle(cubit.state.offered.single);
      await _settle();
      cubit.setInvoiceDiscount(const DiscountSpec.percent(2000), reasonCode: 'family');
      expect(cubit.state.overLimit, isTrue);
      expect(cubit.state.discountPct, 20);
      expect(cubit.canSave, isFalse);

      final String first = cubit.invoiceId;
      cubit.setApproval('ap1');
      expect(cubit.canSave, isTrue);

      // The bill changes: the approval no longer covers it.
      cubit.setInvoiceDiscount(const DiscountSpec.percent(2500), reasonCode: 'family');
      expect(cubit.state.approvalId, isNull);
      expect(asker.dropped, <String>['ap1']);
      expect(cubit.invoiceId, isNot(first));
      expect(cubit.canSave, isFalse);

      cubit.setApproval('ap2');
      await cubit.save(collect: false);
      expect(repo.saved!.approvalId, 'ap2');
      expect(repo.saved!.invoiceId, cubit.invoiceId);
      await cubit.close();
    },
  );

  test(
    'accounts: the services the doctor recorded start ticked, with their teeth and count',
    () async {
      final _Billing repo = _Billing();
      final RecordVisitCubit cubit = _cubit(
        repo,
        args: const RecordVisitArgs(
          contactId: 'c1',
          patientName: 'Ahmed',
          doctorId: 'd1',
          branchId: 'b1',
          currency: 'EGP',
          appointmentId: 'a1',
          recorded: <RecordedService>[RecordedService(itemId: 's1', qty: 2, site: '16, 17')],
        ),
      );
      await _settle();
      await _settle();
      final LineDraft line = cubit.state.picked.single;
      expect(line.service.id, 's1');
      expect(line.qty, 2);
      expect(line.site, '16, 17');
      await cubit.close();
    },
  );

  test('accounts: recorded rows of one service merge into one line', () {
    expect(
      RecordedService.merge(const <RecordedService>[
        RecordedService(itemId: 's1', site: '16'),
        RecordedService(itemId: 's1', site: '17'),
        RecordedService(itemId: 's2'),
      ]),
      const <RecordedService>[
        RecordedService(itemId: 's1', qty: 2, site: '16, 17'),
        RecordedService(itemId: 's2'),
      ],
    );
  });

  test('T043: within the limit no approval is sent with the bill', () async {
    final _Billing repo = _Billing(limit: 50);
    final RecordVisitCubit cubit = _cubit(repo, approvals: _Asker());
    await _settle();
    await cubit.toggle(cubit.state.offered.single);
    await _settle();
    cubit.setInvoiceDiscount(const DiscountSpec.percent(2000), reasonCode: 'family');
    cubit.setApproval('ap1');
    await cubit.save(collect: false);
    expect(repo.saved!.approvalId, isNull);
    await cubit.close();
  });

  test('review D item 21: without billing.price_edit a listed price cannot be changed', () async {
    final _Billing repo = _Billing();
    final RecordVisitCubit cubit = _cubit(repo);
    await _settle();
    await cubit.toggle(cubit.state.offered.single);
    await _settle();
    final LineDraft line = cubit.state.picked.single;
    expect(line.listMinor, 50000);
    expect(cubit.canChangePrice(line), isFalse);
    cubit.setUnitPrice(line.service.id, 1000);
    expect(cubit.state.picked.single.unitMinor, 50000);
    await cubit.close();
  });

  RecordVisitCubit sheetCubit(_Billing repo, {String? appointmentId}) => RecordVisitCubit(
    args: RecordVisitArgs(
      contactId: 'c1',
      patientName: 'Ahmed',
      doctorId: 'd1',
      branchId: 'b1',
      currency: 'EGP',
      appointmentId: appointmentId,
    ),
    member: const CurrentMember(
      memberId: 'm',
      displayName: 'Mona',
      roleKey: RoleKey.receptionist,
      permissions: <Permission>{
        Permission.visitsRecord,
        Permission.billingIssue,
        Permission.billingCollect,
        Permission.billingPriceEdit,
      },
    ),
    roundMinor: 100,
    watchOffered: _Offered(),
    watchRules: WatchClinicRulesUsecase(repo: _Rules()),
    loadLimit: LoadDiscountLimitUsecase(repo: repo),
    watchDiagnoses: WatchDiagnosesUsecase(repo: repo),
    watchMethods: WatchPaymentMethodsUsecase(repo: repo),
    watchBalance: WatchPatientBalanceUsecase(repo: repo),
    resolvePrice: ResolveListPriceUsecase(repo: repo),
    record: RecordVisitAndBillUsecase(repo: repo),
  );

  testWidgets('F26: the visit sheet says not saved when its appointment change was refused', (
    WidgetTester tester,
  ) async {
    registerParkedChange(<String>{'a-1'});
    addTearDown(getIt.reset);
    final RecordVisitCubit cubit = sheetCubit(_Billing(), appointmentId: 'a-1');
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext context, _) => Scaffold(
            body: TextButton(
              key: const ValueKey<String>('open'),
              onPressed: () => showRecordVisitSheet(context, createCubit: () => cubit),
              child: const Text('open'),
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router, settle: false);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey<String>('open')));
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(find.byKey(const ValueKey<String>('record_not_saved')), findsOneWidget);
  });

  testWidgets('tick a service, edit its price, take part of it and save', (
    WidgetTester tester,
  ) async {
    final _Billing repo = _Billing();
    final RecordVisitCubit cubit = sheetCubit(repo);
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext context, _) => Scaffold(
            body: Center(
              child: TextButton(
                key: const ValueKey<String>('open'),
                onPressed: () => showRecordVisitSheet(context, createCubit: () => cubit),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router, settle: false);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey<String>('open')));
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }

    await tester.tap(find.byKey(const ValueKey<String>('svc_s1')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(cubit.state.picked.single.unitMinor, 50000);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('price_s1')),
        matching: find.byType(TextField),
      ),
      '450',
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(cubit.state.picked.single.unitMinor, 45000);

    await tester.enterText(
      find.descendant(of: find.byType(AppMoneyField).last, matching: find.byType(TextField)),
      '200',
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey<String>('save_print')));
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }

    final RecordVisitParams p = repo.saved!;
    expect(p.lines.single.unitPriceMinor, 45000);
    expect(p.lines.single.listPriceMinor, 50000);
    expect(p.collect!.amountMinor, 20000);
    expect(p.collect!.methodId, 'm1');
  });
}
