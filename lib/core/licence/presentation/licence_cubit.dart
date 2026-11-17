import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/domain/entities/licence_view.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

/// The licence for the whole app, created once at start and provided above the router. It holds
/// the last good [LicenceView]; a read error never changes it.
class LicenceCubit extends Cubit<LicenceView> with WidgetsBindingObserver {
  LicenceCubit({
    required this._watch,
    required this._tick,
    this.persistEvery = const Duration(minutes: 1),
    this.onView,
  }) : super(const LicenceView.open());

  final StreamUsecase<LicenceView, NoParams> _watch;
  final MainUsecase<Unit, NoParams> _tick;
  final Duration persistEvery;

  /// Told of every view that is emitted (the database write guard follows it).
  final void Function(LicenceView view)? onView;

  StreamSubscription<Either<Failure, LicenceView>>? _sub;
  Timer? _timer;

  /// Starts watching. Safe to call more than once.
  void start() {
    if (_sub == null) {
      WidgetsFlutterBinding.ensureInitialized().addObserver(this);
    }
    _sub ??= _watch(params: const NoParams()).listen((Either<Failure, LicenceView> r) {
      r.fold((Failure _) {}, (LicenceView v) {
        if (!isClosed) {
          onView?.call(v);
          emit(v);
        }
      });
    });
    _timer ??= Timer.periodic(persistEvery, (Timer _) {
      if (!isClosed) {
        unawaited(_tick(params: const NoParams()));
      }
    });
  }

  /// The window is hidden, paused or closing: save the clock now (T042).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && !isClosed) {
      unawaited(saveClock());
    }
  }

  /// The app is closing: save the clock now.
  Future<void> saveClock() => _tick(params: const NoParams());

  @override
  Future<void> close() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _timer = null;
    unawaited(_sub?.cancel());
    _sub = null;
    return super.close();
  }
}
