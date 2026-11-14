import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/domain/params/cash_params.dart';
import 'package:synapse/features/cash/domain/usecases/cash_usecases.dart';

class CashDayState extends Equatable {
  const CashDayState({
    this.loaded = false,
    this.day,
    this.settings = const CashSettings(),
    this.accounts = const <CashAccount>[],
    this.busy = false,
    this.failure,
  });

  final bool loaded;

  /// This PC's open day with its numbers; null when there is none.
  final CashDayView? day;
  final CashSettings settings;

  /// Transfer destinations (never a drawer).
  final List<CashAccount> accounts;
  final bool busy;
  final Failure? failure;

  CashDayState copyWith({
    bool? loaded,
    CashDayView? day,
    bool clearDay = false,
    CashSettings? settings,
    List<CashAccount>? accounts,
    bool? busy,
    Failure? failure,
    bool clearFailure = false,
  }) => CashDayState(
    loaded: loaded ?? this.loaded,
    day: clearDay ? null : (day ?? this.day),
    settings: settings ?? this.settings,
    accounts: accounts ?? this.accounts,
    busy: busy ?? this.busy,
    failure: clearFailure ? null : (failure ?? this.failure),
  );

  @override
  List<Object?> get props => <Object?>[loaded, day, settings, accounts, busy, failure];
}

/// This PC's cash day: live state plus open, close, transfer and reverse. Every action returns the failure
/// (null when it worked) so a dialog can show it in place.
class CashDayCubit extends Cubit<CashDayState> {
  CashDayCubit({
    required this.member,
    required WatchOpenDayUsecase watchOpenDay,
    required WatchCashSettingsUsecase watchSettings,
    required WatchCashAccountsUsecase watchAccounts,
    required this.previousClosingUsecase,
    required this.openUsecase,
    required this.closeUsecase,
    required this.closeOtherUsecase,
    required this.transferUsecase,
    required this.reverseUsecase,
  }) : super(const CashDayState()) {
    _subs
      ..add(
        watchOpenDay(params: const NoParams()).listen((Either<Failure, CashDayView?> r) {
          r.fold(
            (Failure f) => _emit(state.copyWith(failure: f, loaded: true)),
            (CashDayView? d) => _emit(state.copyWith(day: d, clearDay: d == null, loaded: true)),
          );
        }),
      )
      ..add(
        watchSettings(params: const NoParams()).listen((Either<Failure, CashSettings> r) {
          r.fold((_) {}, (CashSettings s) => _emit(state.copyWith(settings: s)));
        }),
      )
      ..add(
        watchAccounts(params: const NoParams()).listen((Either<Failure, List<CashAccount>> r) {
          r.fold(
            (_) {},
            (List<CashAccount> a) =>
                _emit(state.copyWith(accounts: a.where((CashAccount x) => x.isActive).toList())),
          );
        }),
      );
  }

  final CurrentMember? member;
  final PreviousClosingUsecase previousClosingUsecase;
  final OpenCashDayUsecase openUsecase;
  final CloseCashDayUsecase closeUsecase;
  final CloseOtherPcDayUsecase closeOtherUsecase;
  final TransferCashUsecase transferUsecase;
  final ReverseTransferUsecase reverseUsecase;
  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];

  void _emit(CashDayState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  /// The last closing's counted amount; asked only after the opening count is typed (blind count).
  Future<int?> previousClosing() async =>
      (await previousClosingUsecase(params: const NoParams())).getOrElse(() => null);

  Future<Failure?> _run(Future<Either<Failure, String>> Function() action) async {
    _emit(state.copyWith(busy: true, clearFailure: true));
    final Either<Failure, String> r = await action();
    return r.fold(
      (Failure f) {
        _emit(state.copyWith(busy: false, failure: f));
        return f;
      },
      (_) {
        _emit(state.copyWith(busy: false, clearFailure: true));
        return null;
      },
    );
  }

  Future<Failure?> openDay(OpenDayParams p) =>
      _run(() => openUsecase(params: (member: member, params: p)));

  Future<Failure?> closeDay(CloseDayParams p, {bool otherPc = false}) => _run(
    () => otherPc
        ? closeOtherUsecase(params: (member: member, params: p))
        : closeUsecase(params: (member: member, params: p)),
  );

  Future<Failure?> makeTransfer(TransferParams p) =>
      _run(() => transferUsecase(params: (member: member, params: p)));

  Future<Failure?> reverseTransfer(ReverseTransferParams p) =>
      _run(() => reverseUsecase(params: (member: member, params: p)));

  @override
  Future<void> close() {
    for (final StreamSubscription<Object?> s in _subs) {
      unawaited(s.cancel());
    }
    return super.close();
  }
}
