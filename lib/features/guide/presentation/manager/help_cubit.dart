import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/help/help_mode.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/guide/domain/guide_usecases.dart';
import 'package:synapse/features/guide/domain/help_state.dart';

/// The signed-in member's Help switch (specs/013 R6, US5). Lives for the signed-in session: it
/// counts today as a sign-in day once, follows the member's setting (synced from every PC) and
/// turns the shared widgets' Help lines on or off through [HelpMode].
class HelpCubit extends Cubit<HelpState> {
  HelpCubit({
    required this.watchHelpUsecase,
    required this.setHelpUsecase,
    required this.noteHelpDayUsecase,
    required this.helpNoteShownUsecase,
    this.helpMode,
  }) : super(const HelpState()) {
    // Help lines wait for the member's own setting (read at once from this PC's copy).
    _sub = watchHelpUsecase(params: const NoParams()).listen((Either<Failure, HelpState> r) {
      if (isClosed) {
        return;
      }
      // A read error keeps the last known setting.
      r.fold((_) {}, (HelpState s) {
        _apply(s);
        emit(s);
      });
    });
    unawaited(noteHelpDayUsecase(params: const NoParams()));
  }

  final WatchHelpUsecase watchHelpUsecase;
  final SetHelpUsecase setHelpUsecase;
  final NoteHelpDayUsecase noteHelpDayUsecase;
  final HelpNoteShownUsecase helpNoteShownUsecase;

  /// What the shared widgets listen to; null in tests without one.
  final HelpMode? helpMode;

  StreamSubscription<Either<Failure, HelpState>>? _sub;

  /// Automatic Help has just turned itself off: the one-time note is due.
  bool get showOffNote => state.showOffNote;

  void _apply(HelpState s) => helpMode?.value = s.on;

  /// Turns Help `on`, `off`, or back to automatic (null). Shown at once; synced when online.
  Future<void> setHelp(String? mode) async {
    final HelpState next = HelpState(mode: mode, days: state.days, noteShown: state.noteShown);
    _apply(next);
    emit(next);
    await setHelpUsecase(params: mode);
  }

  /// The one-time note was read: it is not shown again on this PC.
  Future<void> noteShown() async {
    emit(HelpState(mode: state.mode, days: state.days, noteShown: true));
    await helpNoteShownUsecase(params: const NoParams());
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    // Signed out or switched member: the next member's own setting applies.
    helpMode?.value = false;
    return super.close();
  }
}
