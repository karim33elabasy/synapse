import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/inbox/domain/usecases/inbox_usecases.dart';

/// The rail badge of the Inbox: how many conversations wait for a reply, live.
class InboxWaitingCount extends ValueNotifier<int> {
  InboxWaitingCount(WatchWaitingCountUsecase watch) : super(0) {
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
