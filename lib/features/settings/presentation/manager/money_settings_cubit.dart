import 'dart:async';
import 'dart:typed_data';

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
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/domain/params/cash_params.dart';
import 'package:synapse/features/cash/domain/usecases/cash_usecases.dart';
import 'package:synapse/features/settings/domain/usecases/settings_usecases.dart';

class MoneySettingsState extends Equatable {
  const MoneySettingsState({
    this.money = const MoneySettings(),
    this.rules = const ClinicRules(),
    this.methods = const <PaymentMethodEntity>[],
    this.roles = const <RoleMoney>[],
    this.cash = const CashSettings(),
    this.accounts = const <CashAccount>[],
    this.busy = false,
    this.failure,
    this.saved = 0,
  });

  final MoneySettings money;
  final ClinicRules rules;
  final List<PaymentMethodEntity> methods;
  final List<RoleMoney> roles;
  final CashSettings cash;
  final List<CashAccount> accounts;
  final bool busy;
  final Failure? failure;

  /// Counts successful saves, so the screen can say "Saved" once per save.
  final int saved;

  MoneySettingsState copyWith({
    MoneySettings? money,
    ClinicRules? rules,
    List<PaymentMethodEntity>? methods,
    List<RoleMoney>? roles,
    CashSettings? cash,
    List<CashAccount>? accounts,
    bool? busy,
    Failure? Function()? failure,
    int? saved,
  }) => MoneySettingsState(
    money: money ?? this.money,
    rules: rules ?? this.rules,
    methods: methods ?? this.methods,
    roles: roles ?? this.roles,
    cash: cash ?? this.cash,
    accounts: accounts ?? this.accounts,
    busy: busy ?? this.busy,
    failure: failure == null ? this.failure : failure(),
    saved: saved ?? this.saved,
  );

  @override
  List<Object?> get props => <Object?>[
    money,
    rules,
    methods,
    roles,
    cash,
    accounts,
    busy,
    failure,
    saved,
  ];
}

/// Settings → Money and receipts: the clinic's money settings, payment methods, role limits and
/// reason lists. Settings and role limits are saved on the server (online); methods are local rows.
class MoneySettingsCubit extends Cubit<MoneySettingsState> {
  MoneySettingsCubit({
    required this.member,
    required WatchMoneySettingsUsecase watchMoney,
    required WatchClinicRulesUsecase watchRules,
    required WatchPaymentMethodsUsecase watchMethods,
    required WatchRolesMoneyUsecase watchRoles,
    required this.saveRules,
    required this.saveMethod,
    required this.reorderMethods,
    required this.saveRole,
    required WatchCashSettingsUsecase watchCash,
    required WatchCashAccountsUsecase watchAccounts,
    required this.saveAccount,
    required this.uploadLogoUsecase,
    required this.setDestination,
  }) : super(const MoneySettingsState()) {
    _subs
      ..add(
        watchMoney(params: const NoParams()).listen((Either<Failure, MoneySettings> r) {
          r.fold((_) {}, (MoneySettings v) => _emit(state.copyWith(money: v)));
        }),
      )
      ..add(
        watchRules(params: const NoParams()).listen((Either<Failure, ClinicRules> r) {
          r.fold((_) {}, (ClinicRules v) => _emit(state.copyWith(rules: v)));
        }),
      )
      ..add(
        watchMethods(params: const NoParams()).listen((
          Either<Failure, List<PaymentMethodEntity>> r,
        ) {
          r.fold((_) {}, (List<PaymentMethodEntity> v) => _emit(state.copyWith(methods: v)));
        }),
      )
      ..add(
        watchCash(params: const NoParams()).listen((Either<Failure, CashSettings> r) {
          r.fold((_) {}, (CashSettings v) => _emit(state.copyWith(cash: v)));
        }),
      )
      ..add(
        watchAccounts(params: const NoParams()).listen((Either<Failure, List<CashAccount>> r) {
          r.fold((_) {}, (List<CashAccount> v) => _emit(state.copyWith(accounts: v)));
        }),
      )
      ..add(
        watchRoles(params: const NoParams()).listen((Either<Failure, List<RoleMoney>> r) {
          r.fold((_) {}, (List<RoleMoney> v) => _emit(state.copyWith(roles: v)));
        }),
      );
  }

  final CurrentMember? member;
  final SaveClinicRulesUsecase saveRules;
  final SavePaymentMethodUsecase saveMethod;
  final ReorderPaymentMethodsUsecase reorderMethods;
  final SaveRoleMoneyUsecase saveRole;
  final SaveCashAccountUsecase saveAccount;
  final UploadLogoUsecase uploadLogoUsecase;
  final SetMethodDestinationUsecase setDestination;
  final List<StreamSubscription<dynamic>> _subs = <StreamSubscription<dynamic>>[];

  void _emit(MoneySettingsState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  Future<void> _run(Future<Either<Failure, dynamic>> Function() action) async {
    _emit(state.copyWith(busy: true, failure: () => null));
    final Either<Failure, dynamic> r = await action();
    _emit(
      r.fold(
        (Failure f) => state.copyWith(busy: false, failure: () => f),
        (_) => state.copyWith(busy: false, saved: state.saved + 1),
      ),
    );
  }

  /// Saves the money settings (the whole `money` object) on the server.
  Future<void> saveMoney(MoneySettings s) => _run(
    () => saveRules(
      params: SaveClinicRulesParams(patch: <String, dynamic>{'money': s.toJson()}, member: member),
    ),
  );

  /// Saves the cash day settings (the whole `cash` object) on the server.
  Future<void> saveCash(CashSettings c) => _run(
    () => saveRules(
      params: SaveClinicRulesParams(patch: <String, dynamic>{'cash': c.toJson()}, member: member),
    ),
  );

  /// Uploads the logo, then saves its path in the clinic's brand (online).
  Future<void> uploadLogo(Uint8List bytes, String ext) => _run(() async {
    final Either<Failure, String> up = await uploadLogoUsecase(
      params: (member: member, params: (bytes: bytes, ext: ext)),
    );
    return up.fold<Future<Either<Failure, dynamic>>>(
      (Failure f) async => Left<Failure, dynamic>(f),
      (String path) => saveRules(
        params: SaveClinicRulesParams(
          patch: <String, dynamic>{
            // A new version makes every PC download the logo again, even at the same path.
            'brand': <String, dynamic>{
              'logo_path': path,
              'logo_version': DateTime.now().millisecondsSinceEpoch,
            },
          },
          member: member,
        ),
      ),
    );
  });

  Future<void> saveDestination(SaveAccountParams p) =>
      _run(() => saveAccount(params: (member: member, params: p)));

  /// Saves one reason list (`discount`, `void`, `refund` or `expense_reverse`).
  Future<void> saveReasons(String list, List<Reason> reasons) => _run(
    () => saveRules(
      params: SaveClinicRulesParams(
        patch: <String, dynamic>{
          'reasons': <String, dynamic>{
            list: <Map<String, dynamic>>[for (final Reason r in reasons) r.toMap()],
          },
        },
        member: member,
      ),
    ),
  );

  /// Where a non-cash method's money goes; null for "not chosen yet".
  Future<void> setMethodDestination(String methodId, String? accountId) => _run(
    () => setDestination(
      params: (
        member: member,
        params: SetMethodDestinationParams(methodId: methodId, accountId: accountId),
      ),
    ),
  );

  /// Adds an account from a method's dropdown ("+ Add account") and points the method at it.
  Future<void> addAccountFor(String methodId, SaveAccountParams p) => _run(() async {
    final Either<Failure, String> made = await saveAccount(params: (member: member, params: p));
    return made.fold<Future<Either<Failure, dynamic>>>(
      (Failure f) async => Left<Failure, dynamic>(f),
      (String accountId) => setDestination(
        params: (
          member: member,
          params: SetMethodDestinationParams(methodId: methodId, accountId: accountId),
        ),
      ),
    );
  });

  Future<void> saveMethodRow(SaveMethodParams p) =>
      _run(() => saveMethod(params: (member: member, params: p)));

  Future<void> reorder(List<String> ids) =>
      _run(() => reorderMethods(params: (member: member, params: ids)));

  Future<void> saveRoleMoney(String roleId, Map<String, Object?> patch) => _run(
    () => saveRole(
      params: (member: member, params: SaveRoleMoneyParams(roleId: roleId, patch: patch)),
    ),
  );

  @override
  Future<void> close() {
    for (final StreamSubscription<dynamic> s in _subs) {
      unawaited(s.cancel());
    }
    return super.close();
  }
}
