import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_math.dart';
import 'package:synapse/features/doctor_pay/presentation/pay_words.dart';
import 'package:uuid/uuid.dart';

/// What the payout sheet reads, as streams (the route wires the use cases; tests pass fakes).
class PayoutSources {
  const PayoutSources({
    required this.statement,
    required this.plans,
    required this.openDay,
    required this.accounts,
    required this.record,
  });

  /// The doctor's statement for the single day `upTo` (its `dueMinor` is what may be paid).
  final Stream<Statement?> Function(String upTo) statement;

  /// Every version of the doctor's plan (for the withholding percent).
  final Stream<List<PayPlan>> plans;

  /// This PC's open cash day, or null.
  final Stream<CashDayView?> openDay;

  /// The clinic's accounts other than drawers (offered with `cash.oversee`).
  final Stream<List<CashAccount>> accounts;

  /// Inserts one money row; a failure's message key, or null.
  final Future<Either<Failure, String>> Function(DoctorMoney row) record;
}

class PayoutState extends Equatable {
  const PayoutState({
    required this.upTo,
    this.loaded = false,
    this.statement,
    this.plans = const <PayPlan>[],
    this.day,
    this.accounts = const <CashAccount>[],
    this.accountId,
    this.amountMinor = 0,
    this.amountTouched = false,
    this.instalments = 1,
    this.busy = false,
    this.failureKey,
  });

  final String upTo;
  final bool loaded;
  final Statement? statement;
  final List<PayPlan> plans;

  /// This PC's open cash day; null when the drawer is closed.
  final CashDayView? day;
  final List<CashAccount> accounts;

  /// A non-drawer account; null pays from this PC's drawer.
  final String? accountId;
  final int amountMinor;

  /// The amount was typed (it no longer follows what is due).
  final bool amountTouched;
  final int instalments;
  final bool busy;
  final String? failureKey;

  PayoutState copyWith({
    String? upTo,
    bool? loaded,
    Statement? statement,
    List<PayPlan>? plans,
    CashDayView? day,
    bool clearDay = false,
    List<CashAccount>? accounts,
    String? accountId,
    bool drawer = false,
    int? amountMinor,
    bool? amountTouched,
    int? instalments,
    bool? busy,
    String? failureKey,
    bool clearFailure = false,
  }) => PayoutState(
    upTo: upTo ?? this.upTo,
    loaded: loaded ?? this.loaded,
    statement: statement ?? this.statement,
    plans: plans ?? this.plans,
    day: clearDay ? null : (day ?? this.day),
    accounts: accounts ?? this.accounts,
    accountId: drawer ? null : (accountId ?? this.accountId),
    amountMinor: amountMinor ?? this.amountMinor,
    amountTouched: amountTouched ?? this.amountTouched,
    instalments: instalments ?? this.instalments,
    busy: busy ?? this.busy,
    failureKey: clearFailure ? null : (failureKey ?? this.failureKey),
  );

  @override
  List<Object?> get props => <Object?>[
    upTo,
    loaded,
    statement,
    plans,
    day,
    accounts,
    accountId,
    amountMinor,
    amountTouched,
    instalments,
    busy,
    failureKey,
  ];
}

/// What was saved: the payout and/or the advance, for the slip.
class PayoutSaved {
  const PayoutSaved({required this.doctorId, required this.branchId, this.payout, this.advance});

  final String doctorId;
  final String branchId;
  final DoctorMoney? payout;
  final DoctorMoney? advance;

  int get totalMinor => (payout?.amountMinor ?? 0) + (advance?.amountMinor ?? 0);
}

/// The payout sheet's logic (specs/015 US3 T031, US5 T041): what is due up to a date, the
/// withholding, the part above the balance that becomes an advance, the account and the save.
class PayoutCubit extends Cubit<PayoutState> {
  PayoutCubit({
    required this.doctorId,
    required this.branchId,
    required this.today,
    required this.sources,
    this.advanceOnly = false,
    this.orderMinor,
    this.canManage = false,
    this.canOversee = false,
    this.payoutLimitMinor,
  }) : super(PayoutState(upTo: today));

  final String doctorId;
  final String branchId;

  /// The clinic day (`yyyy-MM-dd`).
  final String today;
  final PayoutSources sources;

  /// "Give advance" (no payout part).
  final bool advanceOnly;

  /// The pay order being paid, for a member who cannot see the doctor's balance: the order is what may be paid
  /// (the amount above it is an advance). Null: the balance is what may be paid.
  final int? orderMinor;

  /// `doctors.manage` (or the owner): an advance needs no approval.
  final bool canManage;

  /// `cash.oversee` (or the owner): accounts other than this PC's drawer.
  final bool canOversee;

  /// The role's `max_doctor_payout_minor` (null or 0 = none).
  final int? payoutLimitMinor;

  static const Uuid _uuid = Uuid();

  /// Made before saving so an approval can name the advance; kept until it is saved.
  String _advanceId = _uuid.v4();
  String _payoutId = _uuid.v4();
  DoctorMoney? _written;
  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];
  StreamSubscription<Statement?>? _statementSub;

  String get advanceId => _advanceId;

  int get dueMinor => advanceOnly ? 0 : (orderMinor ?? state.statement?.dueMinor ?? 0);

  /// The part of the amount paid against the balance.
  int get payoutPart => advanceOnly
      ? 0
      : (_written?.amountMinor ?? state.amountMinor.clamp(0, dueMinor < 0 ? 0 : dueMinor));

  /// The part above the balance: an advance taken back later.
  int get advancePart => state.amountMinor - payoutPart;

  int get withholdingBp => advanceOnly ? 0 : (planOn(state.plans, state.upTo)?.withholdingBp ?? 0);

  int get withholdingMinor => PayMath.bp(payoutPart, withholdingBp);

  /// The cash that leaves the account.
  int get cashOutMinor => payoutPart - withholdingMinor + advancePart;

  bool get fromDrawer => state.accountId == null;

  bool get needsApproval => advancePart > 0 && !canManage;

  /// The drawer's cash after this payout; null when not paid from the drawer.
  int? get drawerAfterMinor =>
      fromDrawer && state.day != null ? state.day!.expectedMinor - cashOutMinor : null;

  bool get overLimit {
    final int limit = payoutLimitMinor ?? 0;
    return limit > 0 && payoutPart > limit;
  }

  /// Why Save is off (a message key), or null.
  String? get problemKey {
    if (state.amountMinor <= 0) {
      return DoctorPayStrings.payNothing;
    }
    if (fromDrawer && state.day == null) {
      return DoctorPayStrings.payNoDay;
    }
    if (advancePart > 0 && (state.instalments < 1 || state.instalments > 24)) {
      return DoctorPayStrings.errMoney;
    }
    return null;
  }

  void start() {
    _watchStatement();
    _subs
      ..add(sources.plans.listen((List<PayPlan> p) => _emit(state.copyWith(plans: p))))
      ..add(
        sources.openDay.listen(
          (CashDayView? d) => _emit(state.copyWith(day: d, clearDay: d == null)),
        ),
      )
      ..add(
        sources.accounts.listen(
          (List<CashAccount> a) => _emit(
            state.copyWith(
              accounts: canOversee
                  ? a
                        .where((CashAccount x) => x.isActive && x.kind != CashAccountKind.drawer)
                        .toList()
                  : const <CashAccount>[],
            ),
          ),
        ),
      );
  }

  void _watchStatement() {
    unawaited(_statementSub?.cancel());
    if (advanceOnly || orderMinor != null) {
      _emit(
        state.copyWith(
          loaded: true,
          amountMinor: state.amountTouched || advanceOnly ? null : (orderMinor ?? 0),
        ),
      );
      return;
    }
    _statementSub = sources.statement(state.upTo).listen((Statement? s) {
      final int due = s?.dueMinor ?? 0;
      _emit(
        state.copyWith(
          loaded: true,
          statement: s,
          amountMinor: state.amountTouched ? null : (due > 0 ? due : 0),
        ),
      );
    });
  }

  void _emit(PayoutState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  void setAmount(int minor) =>
      _emit(state.copyWith(amountMinor: minor, amountTouched: true, clearFailure: true));

  void setUpTo(String day) {
    if (day == state.upTo || day.compareTo(today) > 0) {
      return;
    }
    _emit(state.copyWith(upTo: day, clearFailure: true));
    _watchStatement();
  }

  /// Null pays from this PC's drawer.
  void setAccount(String? id) =>
      _emit(state.copyWith(accountId: id, drawer: id == null, clearFailure: true));

  void setInstalments(int n) => _emit(state.copyWith(instalments: n, clearFailure: true));

  /// Saves the payout (up to the balance) and the advance (the rest). [approvalId] is the approved
  /// `doctor_advance` request when one was needed. Null when nothing was saved (see `failureKey`).
  Future<PayoutSaved?> save({String? approvalId}) async {
    if (state.busy || problemKey != null || (needsApproval && approvalId == null)) {
      return null;
    }
    _emit(state.copyWith(busy: true, clearFailure: true));
    final CashDayView? day = fromDrawer ? state.day : null;
    final String? account = fromDrawer ? day?.day.cashAccountId : state.accountId;
    DoctorMoney row(String id, DoctorMoneyKind kind, int amount) => DoctorMoney(
      id: id,
      doctorId: doctorId,
      branchId: branchId,
      kind: kind,
      amountMinor: amount,
      paidAt: today,
      withholdingMinor: kind == DoctorMoneyKind.payout ? withholdingMinor : 0,
      accountId: account,
      cashDayId: day?.day.id,
      instalments: kind == DoctorMoneyKind.advance ? state.instalments : 1,
      periodTo: kind == DoctorMoneyKind.payout ? state.upTo : null,
      approvalId: kind == DoctorMoneyKind.advance ? approvalId : null,
    );
    // A payout written by an earlier try whose advance failed is not written again.
    final DoctorMoney? payout =
        _written ?? (payoutPart > 0 ? row(_payoutId, DoctorMoneyKind.payout, payoutPart) : null);
    final DoctorMoney? advance = advancePart > 0
        ? row(_advanceId, DoctorMoneyKind.advance, advancePart)
        : null;
    for (final DoctorMoney m in <DoctorMoney>[?payout, ?advance]) {
      if (identical(m, _written)) {
        continue;
      }
      final Either<Failure, String> r = await sources.record(m);
      final Failure? f = r.fold((Failure f) => f, (_) => null);
      if (f != null) {
        _emit(state.copyWith(busy: false, failureKey: f.messageKey));
        return null;
      }
      if (m.kind == DoctorMoneyKind.payout) {
        _written = m;
      }
    }
    _written = null;
    _payoutId = _uuid.v4();
    _advanceId = _uuid.v4();
    _emit(state.copyWith(busy: false));
    return PayoutSaved(doctorId: doctorId, branchId: branchId, payout: payout, advance: advance);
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
