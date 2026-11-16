import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/core/approvals/domain/params/approval_params.dart';
import 'package:synapse/core/approvals/domain/usecases/approvals_usecases.dart';
import 'package:synapse/core/approvals/manager/approvals_inbox_cubit.dart';
import 'package:synapse/core/approvals/presentation/approvals_inbox.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/theme/app_theme.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_states.dart';

class _FakeWatch implements WatchPendingApprovalsUsecase {
  _FakeWatch(this.stream);
  final Stream<Either<Failure, List<Approval>>> stream;

  @override
  Stream<Either<Failure, List<Approval>>> call({required NoParams params}) => stream;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDecide implements DecideApprovalUsecase {
  final List<DecideApprovalParams> calls = <DecideApprovalParams>[];
  Either<Failure, void> result = const Right<Failure, void>(null);

  @override
  Future<Either<Failure, void>> call({required DecideApprovalParams params}) async {
    calls.add(params);
    return result;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Approval _a(String id) => Approval(
  id: id,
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

Future<void> _pump(
  WidgetTester t,
  Stream<Either<Failure, List<Approval>>> s,
  _FakeDecide approve,
  _FakeDecide reject,
) async {
  await t.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(const Locale('en')),
      home: Scaffold(
        body: BlocProvider<ApprovalsInboxCubit>(
          create: (_) =>
              ApprovalsInboxCubit(watch: _FakeWatch(s), approve: approve, reject: reject),
          child: const ApprovalsInbox(myDiscountLimitPct: 20),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('loading, then empty', (WidgetTester t) async {
    final StreamController<Either<Failure, List<Approval>>> c =
        StreamController<Either<Failure, List<Approval>>>();
    addTearDown(c.close);
    await _pump(t, c.stream, _FakeDecide(), _FakeDecide());
    expect(find.byType(AppSkeleton), findsOneWidget);
    c.add(const Right<Failure, List<Approval>>(<Approval>[]));
    await t.pump();
    await t.pump();
    expect(find.byType(AppEmptyState), findsOneWidget);
  });

  testWidgets('error state offers a retry', (WidgetTester t) async {
    await _pump(
      t,
      Stream<Either<Failure, List<Approval>>>.value(
        const Left<Failure, List<Approval>>(
          Failure(errorMessage: 'x', messageKey: 'errors.generic'),
        ),
      ),
      _FakeDecide(),
      _FakeDecide(),
    );
    await t.pump();
    await t.pump();
    expect(find.byType(AppErrorState), findsOneWidget);
  });

  testWidgets('approve calls the approve use case', (WidgetTester t) async {
    final _FakeDecide approve = _FakeDecide();
    await _pump(
      t,
      Stream<Either<Failure, List<Approval>>>.value(
        Right<Failure, List<Approval>>(<Approval>[_a('a1')]),
      ),
      approve,
      _FakeDecide(),
    );
    await t.pump();
    await t.pump();
    await t.tap(find.byKey(const ValueKey<String>('approve_a1')));
    await t.pump();
    expect(approve.calls.single.approvalId, 'a1');
  });

  testWidgets('reject asks for a reason first', (WidgetTester t) async {
    final _FakeDecide reject = _FakeDecide();
    await _pump(
      t,
      Stream<Either<Failure, List<Approval>>>.value(
        Right<Failure, List<Approval>>(<Approval>[_a('a1')]),
      ),
      _FakeDecide(),
      reject,
    );
    await t.pump();
    await t.pump();
    await t.tap(find.byKey(const ValueKey<String>('reject_a1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey<String>('reject_confirm')));
    await t.pumpAndSettle();
    expect(reject.calls, isEmpty);
    await t.enterText(find.byKey(const ValueKey<String>('reject_reason')), 'not now');
    await t.tap(find.byKey(const ValueKey<String>('reject_confirm')));
    await t.pumpAndSettle();
    expect(reject.calls.single.rejectReason, 'not now');
  });
}
