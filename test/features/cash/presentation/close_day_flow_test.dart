import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/domain/params/cash_params.dart';
import 'package:synapse/features/cash/domain/repo/cash_repo.dart';
import 'package:synapse/features/cash/domain/usecases/cash_usecases.dart';
import 'package:synapse/features/cash/presentation/close_day_sheet.dart';
import 'package:synapse/features/cash/presentation/manager/cash_day_cubit.dart';

import '../../../helpers/pump_app.dart';

Stream<Either<Failure, T>> _one<T>(T v) => Stream<Either<Failure, T>>.value(Right<Failure, T>(v));

CashDayView _day() => CashDayView(
  day: CashDay(
    id: 'day1',
    branchId: 'b',
    cashAccountId: 'a',
    deviceId: 'x',
    businessDate: '2026-11-14',
    openingMinor: 50000,
    previousClosingMinor: null,
    openingDifferenceReason: null,
    openedBy: 'm',
    openedAt: DateTime.utc(2026, 11, 14, 8),
    autoOpened: false,
  ),
  deviceName: 'PC A',
  cashInMinor: 30000,
  cashOutMinor: -5000,
  transfersMinor: 0,
  methods: const <MethodTotal>[],
  transfers: const <CashTransfer>[],
  lateCount: 0,
);

class _Repo implements CashRepo {
  CloseDayParams? closed;

  @override
  Stream<Either<Failure, CashDayView?>> watchOpenDay() => _one<CashDayView?>(_day());

  @override
  Stream<Either<Failure, CashSettings>> watchSettings() =>
      _one(const CashSettings(countHelper: false));

  @override
  Stream<Either<Failure, List<CashAccount>>> watchAccounts() => _one(const <CashAccount>[]);

  @override
  Future<Either<Failure, String>> closeDay(CloseDayParams params) async {
    closed = params;
    return const Right<Failure, String>('closing1');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('not used');
}

void main() {
  testWidgets('blind closing: count first, then the expected amount, a reason, closed', (
    WidgetTester tester,
  ) async {
    final _Repo repo = _Repo();
    final CashDayCubit cubit = CashDayCubit(
      member: const CurrentMember(
        memberId: 'm',
        displayName: 'Mona',
        roleKey: RoleKey.receptionist,
        permissions: <Permission>{Permission.cashManage},
      ),
      watchOpenDay: WatchOpenDayUsecase(repo: repo),
      watchSettings: WatchCashSettingsUsecase(repo: repo),
      watchAccounts: WatchCashAccountsUsecase(repo: repo),
      previousClosingUsecase: PreviousClosingUsecase(repo: repo),
      openUsecase: OpenCashDayUsecase(repo: repo),
      closeUsecase: CloseCashDayUsecase(repo: repo),
      closeOtherUsecase: CloseOtherPcDayUsecase(repo: repo),
      transferUsecase: TransferCashUsecase(repo: repo),
      reverseUsecase: ReverseTransferUsecase(repo: repo),
    );
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext context, _) => Scaffold(
            body: Center(
              child: TextButton(
                key: const ValueKey<String>('open'),
                onPressed: () => showAppSideSheet<String>(
                  context,
                  builder: (_) => BlocProvider<CashDayCubit>(
                    create: (_) => cubit,
                    child: CloseDaySheet(day: _day(), currency: CurrencyCode.of('EGP')),
                  ),
                ),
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

    // Blind: the expected amount (750.00) is nowhere on screen before the count is confirmed.
    expect(find.textContaining('750.00'), findsNothing);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('count_total')),
        matching: find.byType(TextField),
      ),
      '740',
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey<String>('close_continue')));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('750.00'), findsWidgets);
    expect(find.textContaining('10.00'), findsWidgets);
    AppButton close = tester.widget<AppButton>(find.byKey(const ValueKey<String>('close_confirm')));
    expect(close.onPressed, isNull, reason: 'a reason is needed for a difference');

    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('close_reason')),
        matching: find.byType(TextField),
      ),
      'coins missing',
    );
    await tester.pump(const Duration(milliseconds: 300));
    close = tester.widget<AppButton>(find.byKey(const ValueKey<String>('close_confirm')));
    expect(close.onPressed, isNotNull);
    await tester.tap(find.byKey(const ValueKey<String>('close_confirm')));
    await tester.pump(const Duration(milliseconds: 300));

    expect(repo.closed!.countedMinor, 74000);
    expect(repo.closed!.differenceReason, 'coins missing');
    expect(repo.closed!.dayId, 'day1');
  });
}
