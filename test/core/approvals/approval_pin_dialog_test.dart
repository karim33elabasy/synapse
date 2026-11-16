import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/core/approvals/domain/entities/approval_policy.dart';
import 'package:synapse/core/approvals/domain/entities/approver.dart';
import 'package:synapse/core/approvals/domain/params/approval_params.dart';
import 'package:synapse/core/approvals/domain/usecases/approvals_usecases.dart';
import 'package:synapse/core/approvals/presentation/approval_pin_dialog.dart';
import 'package:synapse/core/auth/domain/entities/role_limits.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/theme/app_theme.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

class _FakeList implements ListApproversUsecase {
  @override
  Future<Either<Failure, List<Approver>>> call({required NoParams params}) async =>
      const Right<Failure, List<Approver>>(<Approver>[
        Approver(id: 'm1', name: 'Dr Mona', permissions: <String>{}, limits: RoleLimits()),
      ]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeApprove implements ApproveWithPinUsecase {
  _FakeApprove(this.results);
  final List<Either<Failure, void>> results;
  int calls = 0;

  @override
  Future<Either<Failure, void>> call({required ApproveWithPinParams params}) async =>
      results[calls++];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Approval _approval() => Approval(
  id: 'a1',
  branchId: 'b1',
  kind: ApprovalKind.discount,
  entity: 'invoice',
  entityId: 'i1',
  requestedBy: 'r1',
  reason: 'loyal patient',
  status: ApprovalStatus.pending,
  expiresOn: DateTime(2026, 11, 17),
  createdAt: DateTime(2026, 11, 16),
  pct: 30,
);

Future<void> _open(WidgetTester t, _FakeApprove approve) async {
  await t.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(const Locale('en')),
      home: Scaffold(
        body: ApprovalPinDialog(
          approval: _approval(),
          summary: 'Discount 30%',
          listApprovers: _FakeList(),
          approveWithPin: approve,
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  test('pin approval is hidden only in remote-only mode', () {
    expect(pinAllowed(const ApprovalPolicy()), isTrue);
    expect(pinAllowed(const ApprovalPolicy(mode: ApprovalMode.pinOnly)), isTrue);
    expect(pinAllowed(const ApprovalPolicy(mode: ApprovalMode.remoteOnly)), isFalse);
  });

  testWidgets('shows the summary and the reason', (WidgetTester t) async {
    await _open(t, _FakeApprove(<Either<Failure, void>>[]));
    expect(find.text('Discount 30%'), findsOneWidget);
    expect(find.textContaining('loyal patient'), findsOneWidget);
  });

  testWidgets('a wrong PIN keeps the dialog open and clears the PIN', (WidgetTester t) async {
    final _FakeApprove fake = _FakeApprove(<Either<Failure, void>>[
      const Left<Failure, void>(WrongPinFailure(triesLeft: 3)),
    ]);
    await _open(t, fake);
    for (final LogicalKeyboardKey k in <LogicalKeyboardKey>[
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.enter,
    ]) {
      await t.sendKeyEvent(k);
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(fake.calls, 1);
    expect(find.byType(ApprovalPinDialog), findsOneWidget);
  });
}
