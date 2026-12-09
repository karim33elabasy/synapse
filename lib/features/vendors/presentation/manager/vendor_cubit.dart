import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/domain/expenses_usecases.dart';
import 'package:synapse/features/vendors/domain/vendor_entities.dart';
import 'package:synapse/features/vendors/domain/vendor_statement.dart';
import 'package:synapse/features/vendors/domain/vendors_repo.dart';
import 'package:synapse/features/vendors/domain/vendors_usecases.dart';

class VendorState extends Equatable {
  const VendorState({
    this.loaded = false,
    this.vendor,
    this.bills = const <VendorBill>[],
    this.payments = const <VendorPayment>[],
    this.categories = const <ExpenseCategory>[],
    this.failure,
  });

  /// The vendors were read (a missing [vendor] after that means it does not exist here).
  final bool loaded;
  final Vendor? vendor;
  final List<VendorBill> bills;
  final List<VendorPayment> payments;
  final List<ExpenseCategory> categories;
  final Failure? failure;

  VendorStatement get statement => VendorStatement.build(bills, payments);

  VendorState copyWith({
    bool? loaded,
    Vendor? Function()? vendor,
    List<VendorBill>? bills,
    List<VendorPayment>? payments,
    List<ExpenseCategory>? categories,
    Failure? Function()? failure,
  }) => VendorState(
    loaded: loaded ?? this.loaded,
    vendor: vendor == null ? this.vendor : vendor(),
    bills: bills ?? this.bills,
    payments: payments ?? this.payments,
    categories: categories ?? this.categories,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => <Object?>[loaded, vendor, bills, payments, categories, failure];
}

/// One vendor: its card, its bills on account and the money paid to it, as a statement.
class VendorCubit extends Cubit<VendorState> {
  VendorCubit({
    required this.vendorId,
    required this.watchVendors,
    required this.watchBills,
    required this.watchPayments,
    required this.watchCategories,
    required this.saveVendor,
    required this.recordBill,
    required this.reverseBill,
  }) : super(const VendorState());

  final String vendorId;
  final WatchVendorsUsecase watchVendors;
  final WatchVendorBillsUsecase watchBills;
  final WatchVendorPaymentsUsecase watchPayments;
  final WatchExpenseCategoriesUsecase watchCategories;
  final SaveVendorUsecase saveVendor;
  final RecordVendorBillUsecase recordBill;
  final ReverseVendorBillUsecase reverseBill;

  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];

  void start() {
    void on<T>(Stream<Either<Failure, T>> s, VendorState Function(T v) apply) {
      _subs.add(
        s.listen(
          (Either<Failure, T> e) =>
              _emit(e.fold((Failure f) => state.copyWith(loaded: true, failure: () => f), apply)),
        ),
      );
    }

    on<List<Vendor>>(
      watchVendors(params: const NoParams()),
      (List<Vendor> v) => state.copyWith(
        loaded: true,
        vendor: () => v.where((Vendor x) => x.id == vendorId).firstOrNull,
        failure: () => null,
      ),
    );
    on<List<VendorBill>>(
      watchBills(params: vendorId),
      (List<VendorBill> v) => state.copyWith(bills: v),
    );
    on<List<VendorPayment>>(
      watchPayments(params: vendorId),
      (List<VendorPayment> v) => state.copyWith(payments: v),
    );
    on<List<ExpenseCategory>>(
      watchCategories(params: const NoParams()),
      (List<ExpenseCategory> v) => state.copyWith(categories: v),
    );
  }

  void _emit(VendorState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  /// The expense item a new vendor of [kind] is paid under (the clinic's preset item, when it is on).
  String? defaultCategoryFor(VendorKind kind) {
    final String? key = kind.presetCategory;
    if (key == null) {
      return null;
    }
    return state.categories
        .where((ExpenseCategory c) => c.presetKey == key && c.isActive)
        .firstOrNull
        ?.id;
  }

  Future<Failure?> save(Vendor v) async =>
      (await saveVendor(params: v)).fold((Failure f) => f, (_) => null);

  Future<Failure?> record(RecordVendorBillParams p) async =>
      (await recordBill(params: p)).fold((Failure f) => f, (_) => null);

  Future<Failure?> reverse(VendorBill bill, String reason) async => (await reverseBill(
    params: ReverseVendorBillParams(bill: bill, reason: reason),
  )).fold((Failure f) => f, (_) => null);

  @override
  Future<void> close() {
    for (final StreamSubscription<Object?> s in _subs) {
      unawaited(s.cancel());
    }
    return super.close();
  }
}
