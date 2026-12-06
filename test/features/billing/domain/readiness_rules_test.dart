import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/failures/billing_failures.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/domain/repo/billing_repo.dart';
import 'package:synapse/features/billing/domain/rules/discount_math.dart';
import 'package:synapse/features/billing/domain/rules/review_rules.dart';
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';

class _Repo implements BillingRepo {
  bool recorded = false;

  @override
  Future<Either<Failure, int?>> maxDiscountPct() async => const Right<Failure, int?>(10);

  @override
  Future<Either<Failure, RecordVisitResult>> recordVisit(RecordVisitParams params) async {
    recorded = true;
    return const Left<Failure, RecordVisitResult>(NotFoundFailure());
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CurrentMember _member(String id, RoleKey role, Set<Permission> perms) =>
    CurrentMember(memberId: id, displayName: id, roleKey: role, permissions: perms);

ReviewFlagEntity _flag(Map<String, dynamic> details) => ReviewFlagEntity(
  id: 'f1',
  entity: 'payments',
  entityId: 'p1',
  rule: ReviewRule.noPermission,
  details: details,
  status: 'open',
  createdAt: DateTime.utc(2026, 12, 6),
);

RecordVisitParams _visit({required bool clinical, bool issue = true}) => RecordVisitParams(
  contactId: 'c1',
  doctorId: 'd1',
  branchId: 'b1',
  roundMinor: 1,
  clinical: clinical,
  issue: issue,
  lines: const <VisitLineParams>[
    VisitLineParams(itemId: 'i1', description: 'Visit', qty: 1, unitPriceMinor: 10000),
  ],
);

/// Readiness fixes (owner decisions D2, D3, F-disc, 2026-12-06).
void main() {
  group('F-disc: the discount cap fails closed', () {
    test('a number from 0 to 100 is the cap', () {
      expect(DiscountMath.capFromLimits('{"max_discount_pct": 10}'), 10);
      expect(DiscountMath.capFromLimits(<String, Object?>{'max_discount_pct': 12.5}), 12);
      expect(DiscountMath.capFromLimits('{"max_discount_pct": 0}'), 0);
      expect(DiscountMath.capFromLimits('{"max_discount_pct": 100}'), 100);
    });

    test('missing, empty, malformed or out of range is 0, never "no cap"', () {
      expect(DiscountMath.capFromLimits('{}'), 0);
      expect(DiscountMath.capFromLimits(null), 0);
      expect(DiscountMath.capFromLimits(''), 0);
      expect(DiscountMath.capFromLimits('{"max_discount_pct": ""}'), 0);
      expect(DiscountMath.capFromLimits('{"max_discount_pct": "ten"}'), 0);
      expect(DiscountMath.capFromLimits('{"max_discount_pct": null}'), 0);
      expect(DiscountMath.capFromLimits('{"max_discount_pct": 150}'), 0);
      expect(DiscountMath.capFromLimits('{"max_discount_pct": -5}'), 0);
      expect(DiscountMath.capFromLimits('not json'), 0);
    });
  });

  group('D2: held entries and who decides', () {
    test('a flag the server marks held is held', () {
      expect(_flag(<String, dynamic>{'held': true}).held, isTrue);
      expect(_flag(<String, dynamic>{}).held, isFalse);
    });

    test('nobody decides their own entry, except the owner', () {
      final ReviewFlagEntity f = _flag(<String, dynamic>{'member_id': 'm1', 'held': true});
      expect(ReviewRules.mayDecide(_member('m1', RoleKey.accountant, <Permission>{}), f), isFalse);
      expect(ReviewRules.mayDecide(_member('m2', RoleKey.accountant, <Permission>{}), f), isTrue);
      expect(ReviewRules.mayDecide(_member('m1', RoleKey.owner, <Permission>{}), f), isTrue);
    });
  });

  group('D3: billing.issue issues invoices without clinical writes', () {
    test('a cashier with billing.issue records the services and the invoice', () async {
      final _Repo repo = _Repo();
      await RecordVisitAndBillUsecase(repo: repo)(
        params: (
          member: _member('c', RoleKey.cashier, <Permission>{Permission.billingIssue}),
          params: _visit(clinical: false),
        ),
      );
      expect(repo.recorded, isTrue);
    });

    test('but not the clinical content', () async {
      final _Repo repo = _Repo();
      final Either<Failure, RecordVisitResult> r = await RecordVisitAndBillUsecase(repo: repo)(
        params: (
          member: _member('c', RoleKey.cashier, <Permission>{Permission.billingIssue}),
          params: _visit(clinical: true),
        ),
      );
      expect(r.fold((Failure f) => f, (_) => null), isA<NoPermissionFailure>());
      expect(repo.recorded, isFalse);
    });

    test('a doctor without billing.issue records the visit but issues no invoice', () async {
      final _Repo repo = _Repo();
      final CurrentMember doctor = _member('d', RoleKey.doctor, <Permission>{
        Permission.visitsRecord,
      });
      final Either<Failure, RecordVisitResult> billed = await RecordVisitAndBillUsecase(repo: repo)(
        params: (member: doctor, params: _visit(clinical: true)),
      );
      expect(billed.fold((Failure f) => f, (_) => null), isA<NoPermissionFailure>());
      expect(repo.recorded, isFalse);
      await RecordVisitAndBillUsecase(repo: repo)(
        params: (member: doctor, params: _visit(clinical: true, issue: false)),
      );
      expect(repo.recorded, isTrue);
    });

    test('a doctor the owner gave billing.issue issues the invoice too', () async {
      final _Repo repo = _Repo();
      await RecordVisitAndBillUsecase(repo: repo)(
        params: (
          member: _member('d', RoleKey.doctor, <Permission>{
            Permission.visitsRecord,
            Permission.billingIssue,
          }),
          params: _visit(clinical: true),
        ),
      );
      expect(repo.recorded, isTrue);
    });

    test('without either permission nothing is recorded', () async {
      final _Repo repo = _Repo();
      await RecordVisitAndBillUsecase(repo: repo)(
        params: (
          member: _member('a', RoleKey.accountant, <Permission>{Permission.billingReview}),
          params: _visit(clinical: false),
        ),
      );
      expect(repo.recorded, isFalse);
    });
  });
}
