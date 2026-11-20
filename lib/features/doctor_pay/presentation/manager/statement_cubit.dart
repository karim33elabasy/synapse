import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/features/doctor_pay/domain/doctor_pay_lookup.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_math.dart';

enum StatementPeriod { today, week, month, lastMonth, custom }

/// What the statement reads (the route wires the use cases; tests pass fakes).
class StatementSources {
  const StatementSources({
    required this.statement,
    required this.plans,
    required this.money,
    required this.labels,
  });

  /// The doctor's statement from one day to another (`yyyy-MM-dd`), live.
  final Stream<Statement?> Function(String from, String to) statement;
  final Stream<List<PayPlan>> plans;

  /// Every money row of the doctor (to know which are already reversed).
  final Stream<List<DoctorMoney>> money;

  /// The patient and service behind each invoice line.
  final Future<Map<String, LineLabel>> Function(List<String> lineIds) labels;
}

class StatementState extends Equatable {
  const StatementState({
    required this.from,
    required this.to,
    this.period = StatementPeriod.month,
    this.loaded = false,
    this.statement,
    this.labels = const <String, LineLabel>{},
    this.plans = const <PayPlan>[],
    this.reversed = const <String>{},
  });

  final StatementPeriod period;
  final String from;
  final String to;
  final bool loaded;
  final Statement? statement;
  final Map<String, LineLabel> labels;
  final List<PayPlan> plans;

  /// Ids of the money rows that already have a reversal.
  final Set<String> reversed;

  StatementState copyWith({
    StatementPeriod? period,
    String? from,
    String? to,
    bool? loaded,
    Statement? statement,
    Map<String, LineLabel>? labels,
    List<PayPlan>? plans,
    Set<String>? reversed,
  }) => StatementState(
    period: period ?? this.period,
    from: from ?? this.from,
    to: to ?? this.to,
    loaded: loaded ?? this.loaded,
    statement: statement ?? this.statement,
    labels: labels ?? this.labels,
    plans: plans ?? this.plans,
    reversed: reversed ?? this.reversed,
  );

  @override
  List<Object?> get props => <Object?>[
    period,
    from,
    to,
    loaded,
    statement,
    labels,
    plans,
    reversed,
  ];
}

/// The doctor's statement for a period (specs/015 US4 T037), live.
class StatementCubit extends Cubit<StatementState> {
  StatementCubit({
    required this.doctorId,
    required this.today,
    required this.sources,
    this.weekStart = DateTime.saturday,
    String? from,
    String? to,
  }) : super(
         from != null && to != null
             ? StatementState(period: StatementPeriod.custom, from: from, to: to)
             : StatementState(from: PayDay.monthStart(today), to: today),
       );

  final String doctorId;

  /// The clinic day (`yyyy-MM-dd`).
  final String today;
  final StatementSources sources;

  /// The clinic's first day of the week (`DateTime.saturday`…).
  final int weekStart;

  StreamSubscription<Statement?>? _statementSub;
  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];

  void start() {
    _watch();
    _subs
      ..add(sources.plans.listen((List<PayPlan> p) => _emit(state.copyWith(plans: p))))
      ..add(
        sources.money.listen(
          (List<DoctorMoney> m) => _emit(
            state.copyWith(
              reversed: <String>{
                for (final DoctorMoney x in m)
                  if (x.reversesId != null) x.reversesId!,
              },
            ),
          ),
        ),
      );
  }

  void _watch() {
    unawaited(_statementSub?.cancel());
    _statementSub = sources.statement(state.from, state.to).listen((Statement? s) async {
      final List<String> ids = <String>{
        for (final StatementLine l in s?.lines ?? const <StatementLine>[])
          if (l.earning?.invoiceLineId != null &&
              !state.labels.containsKey(l.earning!.invoiceLineId))
            l.earning!.invoiceLineId!,
      }.toList();
      final Map<String, LineLabel> more = ids.isEmpty
          ? const <String, LineLabel>{}
          : await sources.labels(ids);
      _emit(
        state.copyWith(
          loaded: true,
          statement: s,
          labels: more.isEmpty ? null : <String, LineLabel>{...state.labels, ...more},
        ),
      );
    });
  }

  void _emit(StatementState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  /// The days a quick choice covers.
  (String, String) rangeOf(StatementPeriod p) {
    switch (p) {
      case StatementPeriod.today:
        return (today, today);
      case StatementPeriod.week:
        final int back = (PayDay.parse(today).weekday - weekStart) % 7;
        return (PayDay.add(today, -back), today);
      case StatementPeriod.month:
        return (PayDay.monthStart(today), today);
      case StatementPeriod.lastMonth:
        final String lastDay = PayDay.add(PayDay.monthStart(today), -1);
        return (PayDay.monthStart(lastDay), lastDay);
      case StatementPeriod.custom:
        return (state.from, state.to);
    }
  }

  void setPeriod(StatementPeriod p) {
    final (String from, String to) = rangeOf(p);
    _emit(state.copyWith(period: p, from: from, to: to));
    _watch();
  }

  /// A custom range; the days are swapped when given the wrong way round.
  void setRange(String from, String to) {
    final bool swap = from.compareTo(to) > 0;
    _emit(
      state.copyWith(period: StatementPeriod.custom, from: swap ? to : from, to: swap ? from : to),
    );
    _watch();
  }

  @override
  Future<void> close() async {
    await _statementSub?.cancel();
    for (final StreamSubscription<Object?> s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
