import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';

/// A doctor as the Money tab lists them.
class MoneyDoctor extends Equatable {
  const MoneyDoctor({required this.id, required this.name, this.branchIds});

  final String id;
  final String name;

  /// Null works in every branch.
  final List<String>? branchIds;

  @override
  List<Object?> get props => <Object?>[id, name, branchIds];
}

/// One card of the Money tab.
class MoneyRow extends Equatable {
  const MoneyRow({required this.doctor, this.plan, this.balance});

  final MoneyDoctor doctor;
  final PayPlan? plan;
  final DoctorBalance? balance;

  int get dueMinor => balance?.dueMinor ?? 0;

  @override
  List<Object?> get props => <Object?>[doctor, plan, balance];
}

/// The streams the Money tab reads (the route wires the use cases).
class MoneySources {
  const MoneySources({
    required this.doctors,
    required this.balances,
    required this.plans,
    required this.branches,
  });

  final Stream<List<MoneyDoctor>> doctors;
  final Stream<List<DoctorBalance>> balances;

  /// The plan in force today, by doctor id.
  final Stream<Map<String, PayPlan>> plans;

  /// `(id, name)` of each branch.
  final Stream<List<(String, String)>> branches;
}

class MoneyState extends Equatable {
  const MoneyState({
    this.loaded = false,
    this.doctors = const <MoneyDoctor>[],
    this.balances = const <String, DoctorBalance>{},
    this.plans = const <String, PayPlan>{},
    this.branches = const <(String, String)>[],
    this.branchId,
    this.onlyDue = false,
  });

  final bool loaded;
  final List<MoneyDoctor> doctors;
  final Map<String, DoctorBalance> balances;
  final Map<String, PayPlan> plans;
  final List<(String, String)> branches;

  /// Null shows every branch.
  final String? branchId;
  final bool onlyDue;

  /// The cards, after the filters: doctors with money due first, then by name.
  List<MoneyRow> get rows {
    final List<MoneyRow> out = <MoneyRow>[
      for (final MoneyDoctor d in doctors)
        if (branchId == null || d.branchIds == null || d.branchIds!.contains(branchId))
          MoneyRow(doctor: d, plan: plans[d.id], balance: balances[d.id]),
    ];
    return out.where((MoneyRow r) => !onlyDue || r.dueMinor > 0).toList()
      ..sort((MoneyRow a, MoneyRow b) {
        final int byDue = (b.dueMinor > 0 ? 1 : 0).compareTo(a.dueMinor > 0 ? 1 : 0);
        return byDue != 0 ? byDue : a.doctor.name.compareTo(b.doctor.name);
      });
  }

  /// Doctors with no plan in force (the owner's "Set pay" strip).
  List<MoneyDoctor> get withoutPlan => <MoneyDoctor>[
    for (final MoneyDoctor d in doctors)
      if (!plans.containsKey(d.id)) d,
  ];

  MoneyState copyWith({
    bool? loaded,
    List<MoneyDoctor>? doctors,
    Map<String, DoctorBalance>? balances,
    Map<String, PayPlan>? plans,
    List<(String, String)>? branches,
    String? branchId,
    bool allBranches = false,
    bool? onlyDue,
  }) => MoneyState(
    loaded: loaded ?? this.loaded,
    doctors: doctors ?? this.doctors,
    balances: balances ?? this.balances,
    plans: plans ?? this.plans,
    branches: branches ?? this.branches,
    branchId: allBranches ? null : (branchId ?? this.branchId),
    onlyDue: onlyDue ?? this.onlyDue,
  );

  @override
  List<Object?> get props => <Object?>[
    loaded,
    doctors,
    balances,
    plans,
    branches,
    branchId,
    onlyDue,
  ];
}

/// The Money tab (specs/015 US3 T030): every doctor's due, balance and advance, live.
class MoneyCubit extends Cubit<MoneyState> {
  MoneyCubit({required this.sources}) : super(const MoneyState());

  final MoneySources sources;
  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];

  void start() {
    _subs
      ..add(
        sources.doctors.listen(
          (List<MoneyDoctor> d) => _emit(state.copyWith(loaded: true, doctors: d)),
        ),
      )
      ..add(
        sources.balances.listen(
          (List<DoctorBalance> b) => _emit(
            state.copyWith(
              balances: <String, DoctorBalance>{for (final DoctorBalance x in b) x.doctorId: x},
            ),
          ),
        ),
      )
      ..add(sources.plans.listen((Map<String, PayPlan> p) => _emit(state.copyWith(plans: p))))
      ..add(
        sources.branches.listen((List<(String, String)> b) => _emit(state.copyWith(branches: b))),
      );
  }

  void _emit(MoneyState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  void setBranch(String? id) => _emit(state.copyWith(branchId: id, allBranches: id == null));

  void setOnlyDue(bool v) => _emit(state.copyWith(onlyDue: v));

  @override
  Future<void> close() async {
    for (final StreamSubscription<Object?> s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
