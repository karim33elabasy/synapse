import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/domain/expenses_usecases.dart';
import 'package:synapse/features/vendors/domain/vendor_entities.dart';
import 'package:synapse/features/vendors/domain/vendors_usecases.dart';

class VendorsState extends Equatable {
  const VendorsState({
    this.loaded = false,
    this.vendors = const <Vendor>[],
    this.totals = const <String, VendorTotals>{},
    this.categories = const <ExpenseCategory>[],
    this.kind,
    this.owingOnly = false,
    this.query = '',
    this.failure,
  });

  final bool loaded;
  final List<Vendor> vendors;
  final Map<String, VendorTotals> totals;
  final List<ExpenseCategory> categories;

  /// Null: every kind.
  final VendorKind? kind;
  final bool owingOnly;
  final String query;
  final Failure? failure;

  VendorTotals totalsOf(String id) => totals[id] ?? const VendorTotals();

  /// Everything the clinic owes its vendors (vendors the clinic paid ahead are not taken off).
  int get owedMinor => vendors.fold<int>(0, (int sum, Vendor v) {
    final int o = totalsOf(v.id).owedMinor;
    return o > 0 ? sum + o : sum;
  });

  /// What the clinic paid ahead (a vendor's balance below zero), as a positive number.
  int get aheadMinor => vendors.fold<int>(0, (int sum, Vendor v) {
    final int o = totalsOf(v.id).owedMinor;
    return o < 0 ? sum - o : sum;
  });

  int get owingCount => vendors.where((Vendor v) => totalsOf(v.id).owedMinor > 0).length;

  /// The list as filtered: those the clinic owes first (largest first), then by name; a vendor turned
  /// off shows only while something is owed or when searched by name.
  List<Vendor> get shown {
    final String q = SearchNormalizer.normalize(query);
    final List<Vendor> out = <Vendor>[
      for (final Vendor v in vendors)
        if ((kind == null || v.kind == kind) &&
            (!owingOnly || totalsOf(v.id).owedMinor > 0) &&
            (v.isActive || totalsOf(v.id).owedMinor != 0 || q.isNotEmpty) &&
            (q.isEmpty ||
                SearchNormalizer.normalize(v.name).contains(q) ||
                v.phone.contains(query.trim()) ||
                v.phone2.contains(query.trim())))
          v,
    ];
    out.sort((Vendor a, Vendor b) {
      final int d = totalsOf(b.id).owedMinor.compareTo(totalsOf(a.id).owedMinor);
      return d != 0 ? d : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return out;
  }

  VendorsState copyWith({
    bool? loaded,
    List<Vendor>? vendors,
    Map<String, VendorTotals>? totals,
    List<ExpenseCategory>? categories,
    VendorKind? Function()? kind,
    bool? owingOnly,
    String? query,
    Failure? Function()? failure,
  }) => VendorsState(
    loaded: loaded ?? this.loaded,
    vendors: vendors ?? this.vendors,
    totals: totals ?? this.totals,
    categories: categories ?? this.categories,
    kind: kind == null ? this.kind : kind(),
    owingOnly: owingOnly ?? this.owingOnly,
    query: query ?? this.query,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => <Object?>[
    loaded,
    vendors,
    totals,
    categories,
    kind,
    owingOnly,
    query,
    failure,
  ];
}

/// The vendors list: every card with what the clinic owes it, filters and the card's save.
class VendorsCubit extends Cubit<VendorsState> {
  VendorsCubit({
    required this.watchVendors,
    required this.watchTotals,
    required this.watchCategories,
    required this.saveVendor,
  }) : super(const VendorsState());

  final WatchVendorsUsecase watchVendors;
  final WatchVendorTotalsUsecase watchTotals;
  final WatchExpenseCategoriesUsecase watchCategories;
  final SaveVendorUsecase saveVendor;

  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];

  void start() {
    void on<T>(Stream<Either<Failure, T>> s, VendorsState Function(T v) apply) {
      _subs.add(
        s.listen(
          (Either<Failure, T> e) =>
              _emit(e.fold((Failure f) => state.copyWith(loaded: true, failure: () => f), apply)),
        ),
      );
    }

    on<List<Vendor>>(
      watchVendors(params: const NoParams()),
      (List<Vendor> v) => state.copyWith(loaded: true, vendors: v, failure: () => null),
    );
    on<Map<String, VendorTotals>>(
      watchTotals(params: const NoParams()),
      (Map<String, VendorTotals> v) => state.copyWith(totals: v),
    );
    on<List<ExpenseCategory>>(
      watchCategories(params: const NoParams()),
      (List<ExpenseCategory> v) => state.copyWith(categories: v),
    );
  }

  void retry() {
    for (final StreamSubscription<Object?> s in _subs) {
      unawaited(s.cancel());
    }
    _subs.clear();
    _emit(const VendorsState());
    start();
  }

  void _emit(VendorsState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  void setKind(VendorKind? k) => _emit(state.copyWith(kind: () => k));

  void setOwingOnly(bool v) => _emit(state.copyWith(owingOnly: v));

  void setQuery(String q) => _emit(state.copyWith(query: q));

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

  @override
  Future<void> close() {
    for (final StreamSubscription<Object?> s in _subs) {
      unawaited(s.cancel());
    }
    return super.close();
  }
}
