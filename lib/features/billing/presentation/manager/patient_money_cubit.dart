import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/domain/rules/money_rules.dart';
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';

class PatientMoneyState extends Equatable {
  const PatientMoneyState({
    this.money,
    this.methods = const <PaymentMethodEntity>[],
    this.currency = 'EGP',
    this.rules = const ClinicRules(),
    this.failure,
    this.busy = false,
  });

  final PatientMoney? money;
  final List<PaymentMethodEntity> methods;
  final String currency;
  final ClinicRules rules;
  final Failure? failure;
  final bool busy;

  /// Unpaid invoices, oldest first, with what is still owed: the targets of a payment.
  List<OpenInvoice> get open {
    final List<InvoiceEntity> all = money?.invoices ?? const <InvoiceEntity>[];
    return <OpenInvoice>[
      for (final InvoiceEntity i in all)
        if (i.owedMinor > 0)
          OpenInvoice(id: i.id, number: i.number, issuedAt: i.issuedAt, owedMinor: i.owedMinor),
    ];
  }

  PatientMoneyState copyWith({
    PatientMoney? money,
    List<PaymentMethodEntity>? methods,
    String? currency,
    ClinicRules? rules,
    Failure? failure,
    bool clearFailure = false,
    bool? busy,
  }) => PatientMoneyState(
    money: money ?? this.money,
    methods: methods ?? this.methods,
    currency: currency ?? this.currency,
    rules: rules ?? this.rules,
    failure: clearFailure ? null : (failure ?? this.failure),
    busy: busy ?? this.busy,
  );

  @override
  List<Object?> get props => <Object?>[money, methods, currency, rules, failure, busy];
}

/// A patient's money on the profile: balance, invoices, payments, and the actions on them.
class PatientMoneyCubit extends Cubit<PatientMoneyState> {
  PatientMoneyCubit({
    required this.contactId,
    required this.member,
    required WatchPatientMoneyUsecase watchMoney,
    required WatchPaymentMethodsUsecase watchMethods,
    required WatchClinicRulesUsecase watchRules,
    required this.collectUsecase,
    required this.depositUsecase,
    required this.voidUsecase,
    required this.refundUsecase,
    required String currency,
  }) : super(PatientMoneyState(currency: currency)) {
    _subs
      ..add(
        watchMoney(params: contactId).listen((Either<Failure, PatientMoney> r) {
          r.fold(
            (Failure f) => _emit(state.copyWith(failure: f)),
            (PatientMoney m) => _emit(state.copyWith(money: m, clearFailure: true)),
          );
        }),
      )
      ..add(
        watchRules(params: const NoParams()).listen((Either<Failure, ClinicRules> r) {
          r.fold((_) {}, (ClinicRules v) => _emit(state.copyWith(rules: v)));
        }),
      )
      ..add(
        watchMethods(params: const NoParams())
            .listen((Either<Failure, List<PaymentMethodEntity>> r) {
              r.fold(
                (_) {},
                (List<PaymentMethodEntity> m) => _emit(
                  state.copyWith(methods: m.where((PaymentMethodEntity x) => x.isActive).toList()),
                ),
              );
            }),
      );
  }

  final String contactId;
  final CurrentMember? member;
  final CollectUsecase collectUsecase;
  final TakeDepositUsecase depositUsecase;
  final VoidInvoiceUsecase voidUsecase;
  final RefundUsecase refundUsecase;
  final List<StreamSubscription<dynamic>> _subs = <StreamSubscription<dynamic>>[];

  void _emit(PatientMoneyState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  Future<Either<Failure, T>> _run<T>(Future<Either<Failure, T>> Function() action) async {
    _emit(state.copyWith(busy: true, clearFailure: true));
    final Either<Failure, T> r = await action();
    _emit(
      r.fold(
        (Failure f) => state.copyWith(busy: false, failure: f),
        (_) => state.copyWith(busy: false),
      ),
    );
    return r;
  }

  /// Returns the receipt number, or the refusal.
  Future<Either<Failure, String>> collect(CollectParams p) => _run<String>(
    () async =>
        (await collectUsecase(params: (member: member, params: p)))
            .map((CollectResult r) => r.receiptNo),
  );

  Future<Either<Failure, String>> deposit(DepositParams p) =>
      _run<String>(() => depositUsecase(params: (member: member, params: p)));

  Future<Either<Failure, Unit>> voidInvoice(VoidInvoiceParams p) =>
      _run<Unit>(() => voidUsecase(params: (member: member, params: p)));

  Future<Either<Failure, String>> refund(RefundParams p) =>
      _run<String>(() => refundUsecase(params: (member: member, params: p)));

  @override
  Future<void> close() async {
    for (final StreamSubscription<dynamic> s in _subs) {
      unawaited(s.cancel());
    }
    return super.close();
  }
}
