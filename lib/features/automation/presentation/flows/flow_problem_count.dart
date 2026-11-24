import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/automation/domain/usecases/flow_usecases.dart';

/// The rail badge of Automation: how many flows need attention, live.
class FlowProblemCount extends ValueNotifier<int> {
  FlowProblemCount(WatchFlowProblemCountUsecase watch) : super(0) {
    _sub = watch(params: const NoParams()).listen((Either<Failure, int> r) {
      r.fold((_) {}, (int n) => value = n);
    });
  }

  late final StreamSubscription<Either<Failure, int>> _sub;

  @override
  void dispose() {
    unawaited(_sub.cancel());
    super.dispose();
  }
}
