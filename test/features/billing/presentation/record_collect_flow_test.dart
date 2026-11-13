import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_repo.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/domain/repo/billing_repo.dart';
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';
import 'package:synapse/features/billing/presentation/manager/record_visit_cubit.dart';
import 'package:synapse/features/billing/presentation/record_visit_sheet.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/repo/catalog_repo.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_service_rule_entity.dart';
import 'package:synapse/features/doctors/domain/repo/doctors_repo.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';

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
  Stream<Either<Failure, List<({String id, String name})>>> watchDiagnoses() =>
      _one(const <({String id, String name})>[]);

  @override
  Stream<Either<Failure, PatientBalance>> watchBalance(String contactId) =>
      _one(const PatientBalance(0));

  @override
  Future<Either<Failure, ListPrice>> listPrice(ListPriceParams params) async =>
      const Right<Failure, ListPrice>(ListPrice(50000));

  @override
  Future<Either<Failure, int?>> maxDiscountPct() async => const Right<Failure, int?>(null);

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

void main() {
  testWidgets('tick a service, edit its price, take part of it and save', (
    WidgetTester tester,
  ) async {
    final _Billing repo = _Billing();
    final RecordVisitCubit cubit = RecordVisitCubit(
      args: const RecordVisitArgs(
        contactId: 'c1',
        patientName: 'Ahmed',
        doctorId: 'd1',
        branchId: 'b1',
        currency: 'EGP',
      ),
      member: const CurrentMember(
        memberId: 'm',
        displayName: 'Mona',
        roleKey: RoleKey.receptionist,
        permissions: <Permission>{Permission.visitsRecord, Permission.billingCollect},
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
