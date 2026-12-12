import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/repo/billing_repo.dart';
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';
import 'package:synapse/features/billing/presentation/manager/review_cubit.dart';
import 'package:synapse/features/billing/presentation/review_screen.dart';

import '../../../helpers/pump_app.dart';

class _Repo implements BillingRepo {
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError();
}

class _Watch extends WatchReviewFlagsUsecase {
  const _Watch(this.flags) : super(repo: const _NoRepoHolder());
  final List<ReviewFlagEntity> flags;

  @override
  Stream<Either<Failure, List<ReviewFlagEntity>>> call({required NoParams params}) =>
      Stream<Either<Failure, List<ReviewFlagEntity>>>.value(
        Right<Failure, List<ReviewFlagEntity>>(flags),
      );
}

class _NoRepoHolder implements BillingRepo {
  const _NoRepoHolder();
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError();
}

ReviewFlagEntity _flag(String id, String entity, ReviewRule rule) => ReviewFlagEntity(
  id: id,
  entity: entity,
  entityId: 'e$id',
  rule: rule,
  details: const <String, dynamic>{},
  status: 'open',
  createdAt: DateTime.utc(2026, 12, 1),
  label: 'x',
);

/// QA2 F59: To review offered Reverse on a cash difference (a day's closing), which cannot be reversed.
void main() {
  testWidgets('a cash difference offers Accept only; a payment offers Reverse and Accept', (
    WidgetTester tester,
  ) async {
    final ReviewCubit cubit = ReviewCubit(
      member: null,
      watchFlags: _Watch(<ReviewFlagEntity>[
        _flag('1', 'cash_day_closings', ReviewRule.cashDifference),
        _flag('2', 'payments', ReviewRule.overRefund),
      ]),
      decide: DecideReviewFlagUsecase(repo: _Repo()),
      currency: 'EGP',
    );
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: BlocProvider<ReviewCubit>.value(value: cubit, child: const ReviewScreen()),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router);
    expect(find.byKey(const ValueKey<String>('accept_1')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('reverse_1')), findsNothing);
    expect(find.byKey(const ValueKey<String>('reverse_2')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('accept_2')), findsOneWidget);
  });
}
