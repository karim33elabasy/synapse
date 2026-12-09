import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/repo/doctors_repo.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/domain/expenses_repo.dart';
import 'package:synapse/features/expenses/domain/expenses_usecases.dart';
import 'package:synapse/features/expenses/presentation/manager/expense_form_cubit.dart';
import 'package:synapse/features/vendors/domain/vendor_entities.dart';
import 'package:synapse/features/vendors/domain/vendors_repo.dart';
import 'package:synapse/features/vendors/domain/vendors_usecases.dart';

Stream<Either<Failure, T>> _one<T>(T v) => Stream<Either<Failure, T>>.value(Right<Failure, T>(v));

class _Expenses extends Fake implements ExpensesRepo {
  @override
  Stream<Either<Failure, List<ExpenseCategory>>> watchCategories() => _one(const <ExpenseCategory>[
    ExpenseCategory(id: 'lab', nameAr: 'معمل', nameEn: 'Lab', scope: ExpenseScope.doctor),
    ExpenseCategory(id: 'power', nameAr: 'كهرباء', nameEn: 'Power'),
  ]);

  @override
  Stream<Either<Failure, List<ExpenseAccount>>> watchAccounts() =>
      _one(const <ExpenseAccount>[ExpenseAccount(id: 'safe', kind: 'safe', name: 'Safe')]);

  @override
  Stream<Either<Failure, ({String dayId, String accountId})?>> watchOpenDay() =>
      _one<({String dayId, String accountId})?>(null);

  @override
  Stream<Either<Failure, bool>> watchRecordVat() => _one(false);

  @override
  Future<Either<Failure, List<String>>> recentPayees() async =>
      const Right<Failure, List<String>>(<String>[]);
}

class _Doctors extends Fake implements DoctorsRepo {
  @override
  Stream<Either<Failure, List<DoctorEntity>>> watchDoctors({
    String query = '',
    bool includeInactive = false,
  }) => _one(const <DoctorEntity>[]);
}

class _Vendors extends Fake implements VendorsRepo {
  @override
  Stream<Either<Failure, List<Vendor>>> watchVendors() => _one(const <Vendor>[
    Vendor(id: 'lab1', name: 'Smile Lab', kind: VendorKind.lab, defaultCategoryId: 'lab'),
    Vendor(id: 'shop', name: 'Corner Shop'),
  ]);

  @override
  Stream<Either<Failure, Map<String, VendorTotals>>> watchTotals() => _one(
    const <String, VendorTotals>{'lab1': VendorTotals(billedMinor: 80050, paidMinor: 60000)},
  );
}

void main() {
  late ExpenseFormCubit cubit;

  setUp(() async {
    final _Expenses e = _Expenses();
    final _Vendors v = _Vendors();
    cubit = ExpenseFormCubit(
      member: null,
      branchId: 'b',
      deviceId: 'pc',
      today: DateTime(2026, 12, 9),
      watchCategories: WatchExpenseCategoriesUsecase(repo: e),
      watchAccounts: WatchExpenseAccountsUsecase(repo: e),
      watchOpenDay: WatchOpenExpenseDayUsecase(repo: e),
      watchRecordVat: WatchRecordVatUsecase(repo: e),
      watchDoctors: WatchDoctorsUsecase(repo: _Doctors()),
      recentPayees: RecentPayeesUsecase(repo: e),
      record: RecordExpenseUsecase(repo: e),
      saveTemplate: SaveExpenseTemplateUsecase(repo: e),
      watchVendors: WatchVendorsUsecase(repo: v),
      watchVendorTotals: WatchVendorTotalsUsecase(repo: v),
    )..start();
    await Future<void>.delayed(Duration.zero);
  });
  tearDown(() => cubit.close());

  test('a vendor who is owed: pays their bills, fills Paid to and their usual item', () {
    cubit.setVendor('lab1');
    final ExpenseDraft d = cubit.state.draft;
    expect(d.vendorId, 'lab1');
    expect(d.paysVendor, isTrue);
    expect(d.paidTo, 'Smile Lab');
    expect(d.categoryId, 'lab');
    expect(cubit.state.vendorTotals['lab1']!.owedMinor, 20050);
  });

  test('paying a lab bill never names a doctor or a service (no double charge)', () {
    cubit.setVendor('lab1');
    cubit.setDoctor('d1');
    expect(cubit.forDoctor, isFalse);
    // Bought on the spot from the lab: the item may be charged to a doctor again.
    cubit.setPaysVendor(false);
    expect(cubit.forDoctor, isTrue);
    cubit.setDoctor('d1');
    cubit.setPaysVendor(true);
    expect(cubit.state.draft.doctorId, isNull);
  });

  test('a vendor owed nothing is a purchase paid on the spot; clearing it removes the link', () {
    cubit.setVendor('shop');
    expect(cubit.state.draft.paysVendor, isFalse);
    expect(cubit.state.draft.paidTo, 'Corner Shop');
    cubit.setVendor(null);
    expect(cubit.state.draft.vendorId, isNull);
    expect(cubit.state.draft.paysVendor, isFalse);
  });
}
