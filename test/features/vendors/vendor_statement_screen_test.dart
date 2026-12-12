import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/domain/expenses_repo.dart';
import 'package:synapse/features/expenses/domain/expenses_usecases.dart';
import 'package:synapse/features/vendors/domain/vendor_entities.dart';
import 'package:synapse/features/vendors/domain/vendor_statement.dart';
import 'package:synapse/features/vendors/domain/vendors_repo.dart';
import 'package:synapse/features/vendors/domain/vendors_usecases.dart';
import 'package:synapse/features/vendors/presentation/manager/vendor_cubit.dart';
import 'package:synapse/features/vendors/presentation/vendor_screen.dart';

import '../../helpers/pump_app.dart';

class _Vendors extends Fake implements VendorsRepo {
  final DateTime t = DateTime.utc(2026, 12, 1, 9);

  @override
  Stream<Either<Failure, List<Vendor>>> watchVendors() =>
      Stream<Either<Failure, List<Vendor>>>.value(
        const Right<Failure, List<Vendor>>(<Vendor>[
          Vendor(id: 'v', name: 'Smile Lab', kind: VendorKind.lab),
        ]),
      );

  @override
  Stream<Either<Failure, List<VendorBill>>> watchBills(String vendorId) =>
      Stream<Either<Failure, List<VendorBill>>>.value(
        Right<Failure, List<VendorBill>>(<VendorBill>[
          VendorBill(
            id: 'a',
            vendorId: 'v',
            branchId: 'b',
            amountMinor: 50000,
            billedOn: '2026-11-01',
            createdAt: t,
          ),
          VendorBill(
            id: 'b',
            vendorId: 'v',
            branchId: 'b',
            amountMinor: 30050,
            billedOn: '2026-11-10',
            createdAt: t,
          ),
        ]),
      );

  @override
  Stream<Either<Failure, List<VendorPayment>>> watchPayments(String vendorId) =>
      Stream<Either<Failure, List<VendorPayment>>>.value(
        Right<Failure, List<VendorPayment>>(<VendorPayment>[
          VendorPayment(
            id: 'p',
            vendorId: 'v',
            amountMinor: 60000,
            spentAt: '2026-11-20',
            createdAt: t,
            paysBalance: true,
          ),
        ]),
      );
}

class _Expenses extends Fake implements ExpensesRepo {
  @override
  Stream<Either<Failure, List<ExpenseCategory>>> watchCategories() =>
      Stream<Either<Failure, List<ExpenseCategory>>>.value(
        const Right<Failure, List<ExpenseCategory>>(<ExpenseCategory>[]),
      );
}

void main() {
  testWidgets('the statement shows what is owed and Pay offers exactly that amount', (
    WidgetTester tester,
  ) async {
    final _Vendors repo = _Vendors();
    final VendorCubit cubit = VendorCubit(
      vendorId: 'v',
      watchVendors: WatchVendorsUsecase(repo: repo),
      watchBills: WatchVendorBillsUsecase(repo: repo),
      watchPayments: WatchVendorPaymentsUsecase(repo: repo),
      watchCategories: WatchExpenseCategoriesUsecase(repo: _Expenses()),
      saveVendor: SaveVendorUsecase(repo: repo),
      recordBill: RecordVendorBillUsecase(repo: repo),
      reverseBill: ReverseVendorBillUsecase(repo: repo),
    )..start();
    int? paid;
    Vendor? printed;
    await pumpTranslatedComponent(
      tester,
      BlocProvider<VendorCubit>.value(
        value: cubit,
        child: VendorScreen(
          currency: 'EGP',
          onBack: () {},
          onPay: (BuildContext _, Vendor v, int owed) => paid = owed,
          onPrint: (BuildContext _, Vendor v, VendorStatement s, {required bool save}) async {
            printed = v;
            return true;
          },
        ),
      ),
      size: const Size(1200, 900),
    );
    await tester.pumpAndSettle();

    // 500.00 + 300.50 billed, 600.00 paid: 200.50 owed, the oldest unpaid bill first.
    expect(find.byKey(const ValueKey<String>('vendor_entry_a')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('vendor_entry_b')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('vendor_entry_p')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('vendor_kpi_owed')),
        matching: find.textContaining('200.50'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey<String>('vendor_pay')));
    expect(paid, 20050);

    await tester.tap(find.byKey(const ValueKey<String>('vendor_print')));
    await tester.pump();
    expect(printed?.id, 'v');
    await cubit.close();
  });
}
