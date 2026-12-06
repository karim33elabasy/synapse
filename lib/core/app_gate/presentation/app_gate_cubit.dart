import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/app_gate/domain/app_updater.dart';
import 'package:synapse/core/app_gate/domain/entities/app_lease.dart';
import 'package:synapse/core/app_gate/domain/entities/gate_state.dart';
import 'package:synapse/core/app_gate/domain/usecases/watch_app_gate.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/support/domain/support_info.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

/// What every window shows of the gate.
class GateView extends Equatable {
  const GateView({
    required this.gate,
    this.update = UpdateProgress.idle,
    this.checking = false,
    this.checkFailed = false,
    this.support = SupportInfo.empty,
    this.ready = false,
  });

  final GateState gate;
  final UpdateProgress update;

  /// "Try again" is asking the server now / its last try failed.
  final bool checking;
  final bool checkFailed;
  final SupportInfo support;

  /// False until the first decision: nothing is shown or locked before it.
  final bool ready;

  GateView copyWith({
    GateState? gate,
    UpdateProgress? update,
    bool? checking,
    bool? checkFailed,
    SupportInfo? support,
    bool? ready,
  }) => GateView(
    gate: gate ?? this.gate,
    update: update ?? this.update,
    checking: checking ?? this.checking,
    checkFailed: checkFailed ?? this.checkFailed,
    support: support ?? this.support,
    ready: ready ?? this.ready,
  );

  @override
  List<Object?> get props => <Object?>[gate, update, checking, checkFailed, support, ready];
}

/// The gate for the whole app (every window of it), created once and provided above the router.
class AppGateCubit extends Cubit<GateView> {
  AppGateCubit({
    required this._watch,
    required this._refresh,
    required this._dismiss,
    required this._updater,
    required String version,
    required String platform,
    this._support,
    this.onRefreshed,
    this.contact,
    this.launch,
    this.refreshEvery = const Duration(minutes: 30),
  }) : super(
         GateView(
           gate: GateState(version: version, platform: platform),
         ),
       );

  final StreamUsecase<GateState, NoParams> _watch;
  final MainUsecase<AppLease, NoParams> _refresh;
  final MainUsecase<Unit, ({String name, String value})> _dismiss;
  final AppUpdater _updater;
  final Stream<SupportInfo>? _support;

  /// Told after a new lease was kept (the gate is then worked out again).
  final void Function()? onRefreshed;

  /// Reaches the server first (the heartbeat: it re-anchors the trusted clock, so a clock lock can lift).
  final Future<void> Function()? contact;

  /// Opens a support link.
  final Future<void> Function(Uri uri)? launch;

  /// How often a connected PC renews its lease (every server contact asks; at most this often).
  final Duration refreshEvery;
  DateTime? _lastRefresh;

  StreamSubscription<Either<Failure, GateState>>? _sub;
  StreamSubscription<SupportInfo>? _supportSub;
  StreamSubscription<UpdateProgress>? _updateSub;

  bool get canInstall => _updater.canInstall;

  void start() {
    _sub ??= _watch(params: const NoParams()).listen((Either<Failure, GateState> r) {
      r.fold((Failure _) {}, (GateState g) {
        if (!isClosed) {
          emit(state.copyWith(gate: g, ready: true));
        }
      });
    });
    _supportSub ??= _support?.listen((SupportInfo s) {
      if (!isClosed) {
        emit(state.copyWith(support: s));
      }
    });
  }

  /// "Try again" / "Try to connect": asks the server for a new lease now.
  Future<void> tryConnect() async {
    if (state.checking || isClosed) {
      return;
    }
    emit(state.copyWith(checking: true, checkFailed: false));
    try {
      await contact?.call();
    } on Object {
      // Offline: the lease request below says so.
    }
    final Either<Failure, AppLease> r = await _refresh(params: const NoParams());
    if (isClosed) {
      return;
    }
    emit(state.copyWith(checking: false, checkFailed: r.isLeft()));
    if (r.isRight()) {
      _lastRefresh = DateTime.now();
      onRefreshed?.call();
    }
  }

  /// On a server contact: renews the lease, at most every [refreshEvery] while all is well (at once when locked
  /// or without a lease). Shows nothing.
  Future<void> refreshQuietly() async {
    final DateTime now = DateTime.now();
    final DateTime? last = _lastRefresh;
    final bool due =
        state.gate.locked ||
        state.gate.lease == null ||
        last == null ||
        now.difference(last).abs() >= refreshEvery;
    if (!due || isClosed) {
      return;
    }
    final Either<Failure, AppLease> r = await _refresh(params: const NoParams());
    if (r.isRight()) {
      _lastRefresh = now;
      onRefreshed?.call();
    }
  }

  /// Opens a support link from the lock screen.
  Future<void> open(Uri uri) async => launch?.call(uri);

  Future<void> dismissUpdate() => _dismiss(
    params: (
      name: GateMarks.update,
      value: '${state.gate.lease?.latestVersion}|${state.gate.today}',
    ),
  );

  Future<void> dismissOffline() =>
      _dismiss(params: (name: GateMarks.offline, value: state.gate.today));

  /// "Update now": the in-app update where it is possible, else the download in the browser.
  void startUpdate() {
    final AppLease? lease = state.gate.lease;
    if (lease == null || state.update.busy) {
      unawaited(openWebsite());
      return;
    }
    unawaited(_updateSub?.cancel());
    _updateSub = _updater.update(lease).listen((UpdateProgress p) {
      if (!isClosed) {
        emit(state.copyWith(update: p));
      }
    });
  }

  Future<void> openWebsite() => _updater.openWebsite(state.gate.lease);

  @override
  Future<void> close() {
    unawaited(_sub?.cancel());
    unawaited(_supportSub?.cancel());
    unawaited(_updateSub?.cancel());
    return super.close();
  }
}
