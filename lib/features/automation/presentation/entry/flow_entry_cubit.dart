import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/rule.dart';
import 'package:synapse/features/automation/domain/params/rule_params.dart';
import 'package:synapse/features/automation/domain/usecases/flow_usecases.dart';
import 'package:synapse/features/automation/domain/usecases/rule_usecases.dart';

/// "Enter into a flow…" for a selection of the patients list (specs/017 T035). The state is whether this PC is
/// online (entering needs the internet). Provided by the patients route; nothing shows without [canEnter].
class FlowEntryCubit extends Cubit<bool> {
  FlowEntryCubit({
    required this.canEnter,
    required this.activeFlowsUsecase,
    required this.enterFlowManyUsecase,
    required this.watchOnlineUsecase,
  }) : super(false);

  /// `automation.manage` or `inbox.reply` (the server checks again).
  final bool canEnter;
  final ActiveFlowsUsecase activeFlowsUsecase;
  final EnterFlowManyUsecase enterFlowManyUsecase;
  final WatchOnlineUsecase watchOnlineUsecase;

  StreamSubscription<Either<Failure, bool>>? _sub;

  void start() {
    _sub = watchOnlineUsecase(params: const NoParams()).listen((Either<Failure, bool> r) {
      r.fold((_) {}, (bool on) {
        if (!isClosed) {
          emit(on);
        }
      });
    });
  }

  Future<List<EditorOption>> activeFlows() async =>
      (await activeFlowsUsecase(params: const NoParams())).getOrElse(() => const <EditorOption>[]);

  Future<Either<Failure, EnterManyResult>> enter(EnterFlowManyParams p) =>
      enterFlowManyUsecase(params: p);

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
